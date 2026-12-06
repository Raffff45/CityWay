import 'dart:convert';
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AetDirection {
  final String kind,ref,destination;
  final List<String> stops;
  const AetDirection(this.kind,this.ref,this.destination,this.stops);
  Map<String,dynamic> toJson()=>{'kind':kind,'ref':ref,'destination':destination,'stops':stops};
  factory AetDirection.fromJson(Map<String,dynamic> data)=>AetDirection(data['kind'] as String,data['ref'] as String,data['destination'] as String,(data['stops'] as List).cast<String>());
}
class AetCatalog {
  static const url='https://aet.kz/ru/routes/';
  static const _cache='cityway_aet_directions_v1';
  static List<AetDirection> directions=[];
  static String? notice;
  static String _clean(String s)=>s.replaceAll(RegExp(r'\s+'),' ').trim();
  static String normalize(String value){
    var s=value.toLowerCase();
    const replacements={'ё':'е','ә':'а','ғ':'г','қ':'к','ң':'н','ө':'о','ұ':'у','ү':'у','і':'и','һ':'х'};
    for(final e in replacements.entries){s=s.replaceAll(e.key,e.value);}
    s=s.replaceAll(RegExp(r'(^|\s)(ул\.?|пр\.?|проспект|улица|к-си|д-лы|даңгылы|кошеси)(?=\s|$)'),' ');
    return s.replaceAll(RegExp(r'[^a-zа-я0-9]+'),'');
  }
  static final _routePath=RegExp(r'^/ru/routes/(bus|trolleybus)-([0-9]+[a-zа-я]?)/*$',caseSensitive:false);
  static List<Uri> routeLinks(String source){
    final base=Uri.parse(url);
    final links=<String,Uri>{};
    for(final a in html.parse(source).querySelectorAll('a[href]')){
      final href=a.attributes['href'];
      if(href==null)continue;
      final u=base.resolve(href);
      if(u.scheme!='https'||u.host!=base.host||!_routePath.hasMatch(u.path))continue;
      final canonical=u.replace(query:'',fragment:'');
      links[canonical.path.toLowerCase()]=canonical;
    }
    return links.values.toList();
  }
  /// Route detail pages have an unambiguous transport type and number in URL.
  /// Keep direction order; never interpret a menu as a stop list.
  static List<AetDirection> parse(String source,{Uri? pageUrl}){
    final doc=html.parse(source);
    final result=<AetDirection>[];
    final seen=<String>{};
    final fixed=pageUrl==null?null:_routePath.firstMatch(pageUrl.path);
    String? ref=fixed?.group(2),kind=fixed?.group(1),destination;
    for(final e in doc.querySelectorAll('*')){
      final tag=e.localName;
      if(tag=='script'||tag=='style'||tag=='noscript')continue;
      final text=_clean(e.text);
      if((tag=='h2'||tag=='h3'||tag=='h4'||e.children.isEmpty)){
        final m=RegExp(r'^В сторону\s*:\s*(.+)$',caseSensitive:false).firstMatch(text);
        if(m!=null){destination=m.group(1);continue;}
      }
      if(tag=='ol'||tag=='ul'){
        if(ref!=null&&kind!=null&&destination!=null){
          final stops=e.children.where((v)=>v.localName=='li').map((v)=>_clean(v.text)).where((v)=>v.isNotEmpty).toList();
          final key='$kind/$ref/$destination/${stops.join('|')}';
          if(stops.length>=2&&seen.add(key)){result.add(AetDirection(kind,ref,destination,stops));}
          destination=null;
        }
        continue;
      }
      if(fixed!=null)continue;
      if(e.children.isNotEmpty&&tag!='h1'&&tag!='h2')continue;
      final number=RegExp(r'^№\s*(\d+[А-Яа-яA-Za-z]?)$').firstMatch(text);
      final title=RegExp(r'^(Автобус|Троллейбус)\s*№\s*(\d+[А-Яа-яA-Za-z]?)(?:\s|:|$)',caseSensitive:false).firstMatch(text);
      if(title!=null){
        ref=title.group(2);kind=title.group(1)!.toLowerCase()=='автобус'?'bus':'trolleybus';destination=null;
      }else if(number!=null){
        ref=number.group(1);kind=null;destination=null;
      }else if(RegExp(r'^Автобус(?:\s*[·•]|$)',caseSensitive:false).hasMatch(text)){
        kind='bus';
      }else if(RegExp(r'^Троллейбус(?:\s*[·•]|$)',caseSensitive:false).hasMatch(text)){
        kind='trolleybus';
      }
    }
    return result;
  }
  static List<AetDirection> _read(String? raw){
    if(raw==null)return [];
    try{return (jsonDecode(raw) as List).map((e)=>AetDirection.fromJson(Map<String,dynamic>.from(e as Map))).toList();}catch(_){return [];}
  }
  static String _routeKey(AetDirection d)=>'${d.kind}/${d.ref.toLowerCase()}';
  static Future<List<AetDirection>> load({bool refresh=false}) async{
    final prefs=await SharedPreferences.getInstance();
    final cached=_read(prefs.getString(_cache));
    if(!refresh&&cached.isNotEmpty){directions=cached;notice='Сохранённый справочник перевозчика';return directions;}
    final client=http.Client();
    final failures=<String>[];
    Future<String> page(Uri uri) async{
      final response=await client.get(uri,headers:{'User-Agent':'CityWay educational city guide','Accept':'text/html'}).timeout(const Duration(seconds:12));
      if(response.statusCode!=200)throw Exception('HTTP ${response.statusCode}');
      return utf8.decode(response.bodyBytes,allowMalformed:true);
    }
    final imported=<AetDirection>[];
    try{
      final index=await page(Uri.parse(url));
      imported.addAll(parse(index));
      final links=routeLinks(index);
      final existing=imported.map(_routeKey).toSet();
      final pending=links.where((u){
        final m=_routePath.firstMatch(u.path)!;
        return !existing.contains('${m.group(1)}/${m.group(2)!.toLowerCase()}');
      }).take(80).toList();
      // Four simultaneous pages at most; no request when already imported.
      for(var i=0;i<pending.length;i+=4){
        final batch=pending.skip(i).take(4);
        final result=await Future.wait(batch.map((u)async{
          try{
            final parsed=parse(await page(u),pageUrl:u);
            if(parsed.isEmpty)failures.add('${u.path}: нет списков остановок');
            return parsed;
          }catch(e){failures.add('${u.path}: $e');return <AetDirection>[];}
        }));
        imported.addAll(result.expand((v)=>v));
        // Stop after repeated failures rather than hammering the server.
        if(failures.length>=8)break;
      }
      if(imported.isEmpty)throw FormatException('HTML получен, ссылок на маршруты: ${links.length}; списки остановок не распознаны${failures.isEmpty?'':'; ${failures.first}'}');
      final keys=imported.map(_routeKey).toSet();
      final result=[...imported,...cached.where((d)=>!keys.contains(_routeKey(d)))];
      await prefs.setString(_cache,jsonEncode(result.map((v)=>v.toJson()).toList()));
      directions=result;
      notice='Алматыэлектротранс: получено ${keys.length} маршрутов; в справочнике ${result.map(_routeKey).toSet().length}.${failures.isEmpty?'':' Не все страницы доступны: ${failures.length} ошибок.'}';
      return directions;
    }catch(e){
      directions=cached;
      notice='Алматыэлектротранс: $e. ${cached.isEmpty?'Используется OSM.':'Используется сохранённый справочник.'}';
      return directions;
    }finally{client.close();}
  }
  /// Match unnamed runs only between unique identical anchors, with equal
  /// numbers of intermediate stops. All matching directions must agree.
  /// Never create coordinates, reverse an itinerary or overwrite known names.
  static Map<int,String> fillNames(List<String> names,List<AetDirection> candidates,{required String unknown}){
    final normalized=names.map(normalize).toList();
    final result=<int,String>{};
    for(var i=0;i<names.length;i++){
      if(names[i]!=unknown)continue;
      final begin=i;
      while(i+1<names.length&&names[i+1]==unknown){i++;}
      final end=i;
      if(begin==0||end==names.length-1)continue;
      final left=normalized[begin-1],right=normalized[end+1];
      if(left.length<3||right.length<3||left==right||normalized.where((s)=>s==left).length!=1||normalized.where((s)=>s==right).length!=1)continue;
      final proposed=<List<String>>[];
      for(final direction in candidates){
        final seq=direction.stops.map(normalize).toList();
        if(seq.where((s)=>s==left).length!=1||seq.where((s)=>s==right).length!=1)continue;
        final a=seq.indexOf(left),b=seq.indexOf(right);
        if(b-a!=end-begin+2)continue;
        proposed.add(direction.stops.sublist(a+1,b));
      }
      if(proposed.isEmpty)continue;
      final first=proposed.first;
      if(proposed.any((v)=>v.map(normalize).join('|')!=first.map(normalize).join('|')))continue;
      for(var j=0;j<first.length;j++){
        final name=first[j].trim();
        if(name.isNotEmpty&&name!=unknown){result[begin+j]=name;}
      }
    }
    return result;
  }
}
