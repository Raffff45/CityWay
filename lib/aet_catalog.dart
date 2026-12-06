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
  /// The public route directory contains route numbers, transport type,
  /// direction headings and ordered lists. Reject incomplete/ambiguous blocks.
  static List<AetDirection> parse(String source){
    final doc=html.parse(source);
    final result=<AetDirection>[];
    final seen=<String>{};
    String? ref,kind,destination;
    for(final e in doc.querySelectorAll('*')){
      final tag=e.localName;
      if(tag=='script'||tag=='style')continue;
      if(tag=='h3'||tag=='h4'){
        final h=_clean(e.text);
        final m=RegExp(r'^В сторону\s*:\s*(.+)$',caseSensitive:false).firstMatch(h);
        if(m!=null){destination=m.group(1);continue;}
      }
      if(tag=='ol'){
        if(ref!=null&&kind!=null&&destination!=null){
          final stops=e.children.where((v)=>v.localName=='li').map((v)=>_clean(v.text)).where((v)=>v.isNotEmpty).toList();
          final key='$kind/$ref/$destination/${stops.join('|')}';
          if(stops.length>=2&&seen.add(key)){result.add(AetDirection(kind,ref,destination,stops));}
        }
        destination=null;
        continue;
      }
      if(e.children.isNotEmpty&&tag!='h1'&&tag!='h2')continue;
      final text=_clean(e.text);
      final number=RegExp(r'^№\s*(\d+[А-Яа-яA-Za-z]?)$').firstMatch(text);
      final title=RegExp(r'^(Автобус|Троллейбус)\s*№\s*(\d+[А-Яа-яA-Za-z]?)(?:\s*:|$)',caseSensitive:false).firstMatch(text);
      if(title!=null){
        ref=title.group(2);kind=title.group(1)!.toLowerCase()=='автобус'?'bus':'trolleybus';destination=null;
      }else if(number!=null){
        ref=number.group(1);kind=null;destination=null;
      }else if(RegExp(r'^Автобус\s*[·•]',caseSensitive:false).hasMatch(text)){
        kind='bus';
      }else if(RegExp(r'^Троллейбус\s*[·•]',caseSensitive:false).hasMatch(text)){
        kind='trolleybus';
      }
    }
    return result;
  }
  static List<AetDirection> _read(String? raw){
    if(raw==null)return [];
    try{return (jsonDecode(raw) as List).map((e)=>AetDirection.fromJson(Map<String,dynamic>.from(e as Map))).toList();}catch(_){return [];}
  }
  static Future<List<AetDirection>> load({bool refresh=false}) async{
    final prefs=await SharedPreferences.getInstance();
    final cached=_read(prefs.getString(_cache));
    if(!refresh&&cached.isNotEmpty){directions=cached;notice='Сохранённый справочник перевозчика';return directions;}
    try{
      final response=await http.get(Uri.parse(url),headers:{'User-Agent':'CityWay educational city guide','Accept':'text/html'}).timeout(const Duration(seconds:15));
      if(response.statusCode!=200)throw Exception('HTTP ${response.statusCode}');
      final parsed=parse(utf8.decode(response.bodyBytes));
      final count=parsed.map((d)=>'${d.kind}/${d.ref}').toSet().length;
      // Avoid accepting a menu, a single selected route, or a changed page
      // as a complete carrier directory.
      if(count<10)throw const FormatException('Не удалось распознать полный справочник');
      if(cached.isNotEmpty&&count<cached.map((d)=>'${d.kind}/${d.ref}').toSet().length*.85)throw const FormatException('Неполное обновление справочника');
      await prefs.setString(_cache,jsonEncode(parsed.map((v)=>v.toJson()).toList()));
      directions=parsed;notice='Справочник Алматыэлектротранс загружен';return directions;
    }catch(_){
      directions=cached;notice=cached.isEmpty?'Справочник Алматыэлектротранс не удалось загрузить или распознать. Используется OSM.':'Алматыэлектротранс: используется сохранённый справочник';
      return directions;
    }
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
