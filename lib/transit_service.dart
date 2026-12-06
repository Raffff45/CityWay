import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'route_service.dart';
import 'aet_catalog.dart';
import 'aet_stop_matcher.dart';

enum TransitKind { bus, trolleybus, metro }
extension TransitKindLabel on TransitKind {
  String get label=>switch(this){TransitKind.bus=>'Автобус',TransitKind.trolleybus=>'Троллейбус',TransitKind.metro=>'Метро'};
  double get speed=>switch(this){TransitKind.bus=>18,TransitKind.trolleybus=>16,TransitKind.metro=>32};
  double get wait=>this==TransitKind.metro?6:8;
}
class BusStop {
  final String name;
  final LatLng point;
  final bool canBoard,canExit,fromAet;
  const BusStop(this.name,this.point,{this.canBoard=true,this.canExit=true,this.fromAet=false});
}
class BusLine {
  final String ref,name;
  final List<BusStop> stops;
  final TransitKind kind;
  final bool partial;
  const BusLine(this.ref,this.name,this.stops,{this.kind=TransitKind.bus,this.partial=false});
  String get title=>kind==TransitKind.metro?'Метро · $ref':'${kind.label} №$ref';
}
class _Ride {
  final BusLine line;
  final int from,to;
  const _Ride(this.line,this.from,this.to);
  List<BusStop> get stops=>line.stops.sublist(from,to+1);
}
class TransitUnavailable implements Exception {
  const TransitUnavailable();
  @override String toString()=> 'В доступной базе не найден маршрут с максимум двумя пересадками.';
}
class TransitService {
  static const _cache='cityway_transit_osm_v4';
  static const _namesPreviousCache='cityway_transit_osm_v3';
  static const _previousCache='cityway_transit_osm_v2';
  static const _oldCache='cityway_bus_osm_v1';
  // Discover individual route relations AND route masters; load their full
  // member lists even when a terminus is outside the search rectangle.
  static const _query=r'''
[out:json][timeout:85];
rel["type"="route_master"]["route_master"~"^(bus|trolleybus|subway)$"](43.10,76.70,43.43,77.18)->.masters;
(
  rel["type"="route"]["route"~"^(bus|trolleybus|subway)$"](43.10,76.70,43.43,77.18);
  rel(r.masters)["type"="route"];
)->.routes;
.masters out body;
.routes out body;
(
  node(r.routes);
  way(r.routes:"platform");
  way(r.routes:"platform_entry_only");
  way(r.routes:"platform_exit_only");
  way(r.routes)["public_transport"="platform"];
  way(r.routes)["highway"="bus_stop"];
  way(r.routes)["railway"="platform"];
)->.stops;
.stops out center;
(
  rel(bn.stops)["public_transport"="stop_area"];
  rel(bw.stops)["public_transport"="stop_area"];
)->.areas;
.areas out body;
(
  node(r.areas);
  way(r.areas)["public_transport"="platform"];
  way(r.areas)["railway"="platform"];
  way(r.areas)["railway"="station"];
);
out center;
''';
  // Lightweight fallback avoids expensive stop-area recursion.
  static const _simpleQuery=r'''
[out:json][timeout:55];
rel["type"="route"]["route"~"^(bus|trolleybus|subway)$"](43.10,76.70,43.43,77.18)->.routes;
.routes out body;
(node(r.routes);way(r.routes:"platform");way(r.routes:"platform_entry_only");way(r.routes:"platform_exit_only"););
out center;
''';
  static const _endpoints=[
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];
  static List<BusLine>? _lines;
  static bool stale=false;
  static DateTime? updatedAt;
  // Station order verified against operator and city announcement, 2026-12-02.
  // Coordinates and routable directions come from OSM rather than invented points.
  static const metroStations=['Райымбек батыра','Жибек Жолы','Алмалы','Абая','Байконур','Театр имени Мухтара Ауэзова','Алатау','Сайран','Москва','Сарыарка','Бауыржан Момышулы','Калкаман'];
  static double km(LatLng a,LatLng b)=>const Distance(roundResult:false,calculator:Haversine()).distance(a,b)/1000.0;
  static const unknownStopName='Остановка без названия';
  // Large gaps in the urban stop sequence are not verified travel edges.
  // Keep each known segment, never join disconnected pieces by a straight line.
  static const maxStopGapKm=4.0;
  static String _roleDirection(String role){
    if(role.contains('forward'))return 'forward';
    if(role.contains('backward'))return 'backward';
    return '';
  }
  static String _stopRole(String role){
    if(role.contains('platform'))return 'platform';
    if(role.contains('stop')||role=='station')return 'stop';
    return '';
  }
  static List<BusLine> splitGaps(BusLine line){
    final pieces=<List<BusStop>>[];
    var current=<BusStop>[];
    for(final stop in line.stops){
      if(current.isNotEmpty&&km(current.last.point,stop.point)>maxStopGapKm){
        if(current.length>=2){pieces.add(current);}
        current=<BusStop>[];
      }
      current.add(stop);
    }
    if(current.length>=2){pieces.add(current);}
    final partial=line.partial||pieces.length!=1||(pieces.isNotEmpty&&pieces.single.length!=line.stops.length);
    return [for(final part in pieces)BusLine(line.ref,line.name,part,kind:line.kind,partial:partial)];
  }
  static String? _stopName(Map tags){
    for(final key in ['name:ru','name','official_name:ru','official_name','name:kk','name:en','short_name']){
      final value=tags[key]?.toString().trim();
      if(value!=null&&value.isNotEmpty&&value!='-'&&value!=unknownStopName)return value;
    }
    return null;
  }
  static List<BusLine> parse(String raw){
    final elements=(jsonDecode(raw)['elements'] as List).cast<Map>();
    final nodes=<String,Map>{for(final e in elements) '${e['type']}/${e['id']}':e};
    // An explicitly linked stop area can supply the missing name of a platform
    // or stop_position. Do not guess a name from a nearby unrelated stop.
    final areaNames=<String,Set<String>>{};
    for(final area in elements){
      final tags=area['tags'] as Map? ?? {};
      if(area['type']!='relation'||tags['public_transport']!='stop_area')continue;
      final members=(area['members'] as List? ?? []).whereType<Map>().toList();
      final direct=_stopName(tags);
      final siblingNames=<String>{};
      if(direct==null){
        for(final member in members){
          final node=nodes['${member['type']}/${member['ref']}'];
          final t=node?['tags'] as Map? ?? {};
          final role=(member['role']??'').toString();
          if(!role.startsWith('stop')&&!role.startsWith('platform')&&
            !['platform','stop_position','station'].contains(t['public_transport'])&&
            t['highway']!='bus_stop'&&!['station','halt','platform'].contains(t['railway'])){continue;}
          final name=_stopName(t);if(name!=null){siblingNames.add(name);}
        }
      }
      final name=direct??(siblingNames.length==1?siblingNames.single:null);
      if(name==null)continue;
      for(final member in members){
        final key='${member['type']}/${member['ref']}';
        (areaNames[key]??=<String>{}).add(name);
      }
    }
    final masters=<String,Map>{};
    for(final e in elements){
      final tags=e['tags'] as Map? ?? {};
      if(e['type']!='relation'||tags['type']!='route_master')continue;
      for(final m in (e['members'] as List? ?? [])){
        if(m['type']=='relation'){masters.putIfAbsent(m['ref'].toString(),()=>tags);}
      }
    }
    final lines=<BusLine>[];
    final seenRelations=<String>{};
    final seenDirections=<String>{};
    for(final e in elements){
      final tags=e['tags'] as Map? ?? {};
      final inherited=masters[e['id'].toString()]??{};
      if(tags['type']=='route_master')continue;
      final kind=switch(tags['route']??inherited['route_master']){'bus'=>TransitKind.bus,'trolleybus'=>TransitKind.trolleybus,'subway'=>TransitKind.metro,_=>null};
      if(e['type']!='relation'||kind==null||!seenRelations.add(e['id'].toString()))continue;
      final ref=(tags['ref']??inherited['ref']??(kind==TransitKind.metro?'A':'')).toString().trim();
      if(ref.isEmpty)continue;
      final stops=<BusStop>[];
      final members=(e['members'] as List? ?? []).whereType<Map>().toList();
      final explicitDirections=members.where((m)=>_stopRole((m['role']??'').toString()).isNotEmpty).map((m)=>_roleDirection((m['role']??'').toString())).where((v)=>v.isNotEmpty).toSet();
      // PTv1 relations sometimes mix forward/backward members. Do not assume
      // that their member order gives a complete directed trip.
      final mixed=explicitDirections.length>1;
      final chunks=<List<BusStop>>[];
      String? lastRole,lastId;
      bool incomplete=mixed;
      void flush(){
        if(stops.length>=2){chunks.add(List<BusStop>.of(stops));}
        stops.clear();lastRole=null;lastId=null;
      }
      // In legacy two-way relations keep the explicitly forward members in
      // their recorded order. Do not interleave opposite-direction stops.
      // A missing member marks the sequence partial; the distance guard
      // below still cuts long gaps.
      for(final m in members){
        final role=(m['role']??'').toString();
        if(mixed&&_roleDirection(role)=='backward')continue;
        final n=nodes['${m['type']}/${m['ref']}'];
        if(n==null){
          if(_stopRole(role).isNotEmpty){incomplete=true;}
          continue;
        }
        final t=n['tags'] as Map? ?? {};
        final taggedStop=['platform','stop_position','station'].contains(t['public_transport'])||
          t['highway']=='bus_stop'||['tram_stop','station','halt','platform'].contains(t['railway']);
        final stopRole=_stopRole(role);
        if(stopRole.isEmpty&&!taggedStop)continue;
        if(mixed&&_roleDirection(role).isEmpty){
          // Neutral members may belong to either direction. Do not assign
          // them to a forward trip without explicit evidence.
          continue;
        }
        final lat=n['lat']??n['center']?['lat'],lon=n['lon']??n['center']?['lon'];
        if(lat is! num||lon is! num||!lat.isFinite||!lon.isFinite||lat.abs()>90||lon.abs()>180){incomplete=true;continue;}
        final p=LatLng(lat.toDouble(),lon.toDouble());
        final area=areaNames['${m['type']}/${m['ref']}'];
        final name=_stopName(t)??(area!=null&&area.length==1?area.single:unknownStopName);
        final stop=BusStop(name,p,canBoard:!role.endsWith('exit_only'),canExit:!role.endsWith('entry_only'));
        final id='${m['type']}/${m['ref']}';
        final currentRole=stopRole.isNotEmpty?stopRole:(t['public_transport']=='stop_position'?'stop':'platform');
        final pairedRoles=(lastRole=='stop'&&currentRole=='platform')||(lastRole=='platform'&&currentRole=='stop');
        final matchingArea=area!=null&&area.length==1&&lastId!=null&&
          areaNames[lastId]?.length==1&&areaNames[lastId]!.single==area.single;
        if(stops.isNotEmpty&&(lastId==id||((pairedRoles||matchingArea)&&km(stops.last.point,p)<0.075&&
            (stops.last.name==name||stops.last.name==unknownStopName||name==unknownStopName)))){
          final prev=stops.last;
          stops[stops.length-1]=BusStop(prev.name=='Остановка без названия'?name:prev.name,prev.point,
            canBoard:prev.canBoard&&stop.canBoard,canExit:prev.canExit&&stop.canExit);
          lastRole=currentRole;lastId=id;continue;
        }
        stops.add(stop);lastRole=currentRole;lastId=id;
      }
      flush();
      for(final chunk in chunks){
        final line=BusLine(ref,(tags['name:ru']??tags['name']??inherited['name:ru']??inherited['name']??ref).toString(),chunk,kind:kind,partial:incomplete||chunks.length>1);
        for(final part in splitGaps(line)){
          final fingerprint='${kind.name}/$ref/${part.stops.map((v)=>'${v.point.latitude.toStringAsFixed(5)},${v.point.longitude.toStringAsFixed(5)}:${v.canBoard}:${v.canExit}').join('|')}';
          if(seenDirections.add(fingerprint)){lines.add(part);}
        }
      }
    }
    lines.sort((a,b){final k=a.kind.index.compareTo(b.kind.index);if(k!=0)return k;final x=int.tryParse(a.ref),y=int.tryParse(b.ref);return x!=null&&y!=null?x.compareTo(y):a.ref.compareTo(b.ref);});
    return lines;
  }
  static List<BusLine>? _tryParse(String? raw){
    if(raw==null)return null;
    try{final v=parse(raw);return v.isEmpty?null:v;}catch(_){return null;}
  }
  static Future<List<BusLine>>? _loading;
  static String? loadNotice;
  static int aetNames=0;
  static int aetRoutes=0;
  static int aetSegments=0;
  static int aetRoutableRoutes=0;
  static String? stopIndexNotice;
  static String? _activeRaw;
  static ({int total,int unnamed}) stopNameCoverage(List<BusLine> lines){
    final stops=lines.expand((line)=>line.stops).toList();
    return (total:stops.length,unnamed:stops.where((s)=>s.name==unknownStopName).length);
  }
  static Map<TransitKind,int> routeCounts(List<BusLine> lines)=> {
    for(final kind in TransitKind.values)kind:lines.where((l)=>l.kind==kind).map((l)=>l.ref.toLowerCase().trim()).toSet().length,
  };
  static List<BusLine> enrichWithAet(List<BusLine> lines,List<AetDirection> official){
    final byRoute=<String,List<AetDirection>>{};
    for(final d in official){(byRoute['${d.kind}/${d.ref.toLowerCase()}']??=[]).add(d);}
    return lines.map((line){
      final matches=byRoute['${line.kind.name}/${line.ref.toLowerCase()}']??[];
      final fixes=AetCatalog.fillNames(line.stops.map((s)=>s.name).toList(),matches,unknown:unknownStopName);
      if(fixes.isEmpty)return line;
      return BusLine(line.ref,line.name,[
        for(var i=0;i<line.stops.length;i++)
          if(fixes.containsKey(i))BusStop(fixes[i]!,line.stops[i].point,canBoard:line.stops[i].canBoard,canExit:line.stops[i].canExit,fromAet:true)
          else line.stops[i],
      ],kind:line.kind,partial:line.partial);
    }).toList();
  }
  static const _stopIndexCache='cityway_all_stops_osm_v1';
  static const _stopIndexQuery=r'''
[out:json][timeout:40];
(
 node["highway"="bus_stop"](43.10,76.70,43.43,77.18);
 nwr["public_transport"~"^(platform|stop_position)$"]["bus"="yes"](43.10,76.70,43.43,77.18);
 nwr["public_transport"~"^(platform|stop_position)$"]["trolleybus"="yes"](43.10,76.70,43.43,77.18);
);
out center;
''';
  // Retry a lightweight query on another endpoint if the expanded
  // stop index fails. Populate a missing index even on normal startup.
  static const _stopIndexLight=r'''
[out:json][timeout:25];
node["highway"="bus_stop"](43.10,76.70,43.43,77.18);
out body;
''';
  static Future<String?> _stopIndex({required bool refresh}) async{
    final prefs=await SharedPreferences.getInstance();
    final cached=prefs.getString(_stopIndexCache);
    if(!refresh&&cached!=null){
      stopIndexNotice='Расширенная база остановок сохранена.';
      return cached;
    }
    Object? lastError;
    for(final query in [_stopIndexQuery,_stopIndexLight]){
      for(final endpoint in _endpoints){
        try{
          final r=await http.post(Uri.parse(endpoint),headers:{'User-Agent':'CityWay educational city guide','Accept':'application/json'},body:{'data':query}).timeout(Duration(seconds:query==_stopIndexLight?35:50));
          if(r.statusCode!=200)throw Exception('HTTP ${r.statusCode}');
          final raw=utf8.decode(r.bodyBytes);
          final decoded=jsonDecode(raw) as Map;
          final elements=decoded['elements'];
          if(decoded['remark']!=null||elements is! List||elements.isEmpty)throw const FormatException('Неполный ответ OSM');
          if(cached!=null){
            final old=jsonDecode(cached) as Map;
            final oldElements=old['elements'];
            if(oldElements is List&&elements.length<oldElements.length*.85){
              throw const FormatException('Новая база существенно меньше сохранённой');
            }
          }
          final saved=await prefs.setString(_stopIndexCache,raw);
          stopIndexNotice='Расширенная база: ${elements.length} объектов остановок OSM. ${query==_stopIndexLight?'Облегчённый источник. ':''}${saved?'Сохранено.':'Ошибка сохранения; данные доступны до перезапуска.'}';
          return raw;
        }catch(e){lastError=e;}
      }
    }
    stopIndexNotice='Расширенная база недоступна: $lastError. ${cached==null?'Используются только координаты маршрутов OSM.':'Используется сохранённая расширенная база.'}';
    return cached;
  }
  static List<BusLine> mergeAetSegments(List<BusLine> base,List<MatchedAetSegment> segments){
    final result=[...base];
    final fingerprints=<String>{};
    for(final segment in segments){
      final d=segment.direction;
      final kind=d.kind=='trolleybus'?TransitKind.trolleybus:TransitKind.bus;
      final stops=segment.stops.map((s)=>BusStop(s.name,s.point,fromAet:true)).toList();
      if(stops.length<2)continue;
      final fingerprint='${kind.name}/${d.ref}/${stops.map((s)=>s.point.toString()).join('|')}';
      if(!fingerprints.add(fingerprint))continue;
      // Do not add a duplicate of an existing ordered section.
      final covered=base.any((line){
        if(line.kind!=kind||line.ref.toLowerCase()!=d.ref.toLowerCase()||line.stops.length<stops.length)return false;
        for(var i=0;i<=line.stops.length-stops.length;i++){
          var matches=true;
          for(var j=0;j<stops.length;j++){
            if(km(line.stops[i+j].point,stops[j].point)>.08){matches=false;break;}
          }
          if(matches)return true;
        }
        return false;
      });
      if(covered)continue;
      result.add(BusLine(d.ref,d.destination,stops,kind:kind,partial:true));
    }
    return result;
  }
  static Future<List<BusLine>> _loadCombined({required bool refresh}) async{
    final stopFuture=_stopIndex(refresh:refresh);
    final lines=await _load(refresh:refresh);
    final official=await AetCatalog.load(refresh:refresh);
    final base=enrichWithAet(lines,official);
    final stopRaw=await stopFuture;
    final segments=AetStopMatcher.match(routeRaw:_activeRaw,stopRaw:stopRaw,official:official);
    final result=mergeAetSegments(base,segments);
    aetRoutes=official.map((d)=>'${d.kind}/${d.ref}').toSet().length;
    aetNames=result.expand((l)=>l.stops).where((s)=>s.fromAet).length;
    aetSegments=result.length-base.length;
    aetRoutableRoutes=result.skip(base.length).map((l)=>'${l.kind.name}/${l.ref}').toSet().length;
    return _lines=result;
  }
  static Future<List<BusLine>> load({bool refresh=false}) {
    final pending=_loading;if(pending!=null)return pending;
    if(!refresh&&_lines!=null)return Future.value(_lines!);
    final future=_loadCombined(refresh:refresh);
    _loading=future;
    return future.whenComplete(()=>_loading=null);
  }
  static Future<List<BusLine>> _load({required bool refresh}) async{
    final prefs=await SharedPreferences.getInstance();
    final cachedRaw=prefs.getString(_cache);
    final cached=_tryParse(cachedRaw);
    String? oldRaw;List<BusLine>? old;
    for(final key in [_namesPreviousCache,_previousCache,_oldCache]){
      final raw=prefs.getString(key);
      final parsed=_tryParse(raw);
      if(parsed!=null){old=parsed;oldRaw=raw;break;}
    }
    updatedAt=DateTime.tryParse(prefs.getString('${_cache}_time')??'');
    loadNotice=null;
    if(!refresh&&cached!=null){
      stale=updatedAt==null||DateTime.now().difference(updatedAt!)>const Duration(days:7);
      if(stale)loadNotice='Нажмите обновление, чтобы загрузить свежую базу.';
      _activeRaw=cachedRaw;
      return cached;
    }
    Object? lastError;
    for(final endpoint in _endpoints){
      for(final query in [_query,_simpleQuery]){
      try{
        final res=await http.post(Uri.parse(endpoint),headers:{'User-Agent':'CityWay educational prototype/0.5'},body:{'data':query}).timeout(Duration(seconds:query==_query?95:65));
        if(res.statusCode!=200)throw Exception('HTTP ${res.statusCode}');
        final raw=utf8.decode(res.bodyBytes);
        final root=jsonDecode(raw) as Map;
        if(root['remark']!=null)throw Exception('OSM вернул неполные данные');
        final result=await compute(parse,raw);
        if(result.isEmpty)throw Exception('Нет транспортных данных');
        final previous=cached??old;
        if(previous!=null&&(routeCounts(result)[TransitKind.bus]??0)<(routeCounts(previous)[TransitKind.bus]??0)*.85){
          throw Exception('Получено существенно меньше маршрутов, чем в сохранённой базе');
        }
        await prefs.setString(_cache,raw);
        updatedAt=DateTime.now();
        await prefs.setString('${_cache}_time',updatedAt!.toIso8601String());
        stale=false;_activeRaw=raw;if(query==_simpleQuery){loadNotice='Загружена облегчённая база OSM; часть связанных названий может отсутствовать.';}return result;
      }catch(e){lastError=e;}
      }
    }
    final fallback=cached??old;
    if(fallback!=null&&fallback.isNotEmpty){
      stale=true;loadNotice='OSM: $lastError. Показана ранее сохранённая база.';
      _activeRaw=cached!=null?cachedRaw:oldRaw;
      return fallback;
    }
    throw Exception('Не удалось получить транспортные данные: $lastError');
  }
  static Future<RoadRoute> build(LatLng origin,List<LatLng> destinations,{List<String> destinationNames=const []}) async{
    final lines=await load();
    final args=(origin:origin,destinations:destinations,lines:lines,names:destinationNames);
    try{
      return await compute(_calculate,args);
    }finally{
      if(const bool.fromEnvironment('CITYWAY_TRANSIT_DEBUG')&&destinations.length==1){
        try{
          final report=await compute(_diagnose,args);
          for(final line in report.split('\n')){debugPrintSynchronously(line);}
        }catch(e){debugPrintSynchronously('CITYWAY_TRANSIT_DEBUG: $e');}
      }
    }
  }
  static RoadRoute _calculate(({LatLng origin,List<LatLng> destinations,List<BusLine> lines,List<String> names}) args)=>buildOptions(args.origin,args.destinations,args.lines,destinationNames:args.names);
  static String _diagnose(({LatLng origin,List<LatLng> destinations,List<BusLine> lines,List<String> names}) args)=>
    debugReport(args.origin,args.destinations.single,args.lines,
      destinationName:args.names.isEmpty?'Место':args.names.first);
  static String _lineKey(BusLine line)=>'${line.kind.name}/${line.ref.trim().toLowerCase()}';

  // Diagnostic mode only: check every possible first vehicle separately,
  // with exactly the same search and distance limits as the normal route.
  // Do not print the user's GPS coordinates unless explicitly opted in.
  static String debugReport(LatLng origin,LatLng target,List<BusLine> lines,{String destinationName='Место'}){
    final out=StringBuffer('CITYWAY_TRANSIT_DEBUG BEGIN\n');
    out.writeln('destination=$destinationName; straight_km=${km(origin,target).toStringAsFixed(3)}; sections=${lines.length}');
    if(const bool.fromEnvironment('CITYWAY_TRANSIT_DEBUG_COORDINATES')){
      out.writeln('origin=${origin.latitude},${origin.longitude}; target=${target.latitude},${target.longitude}');
    }
    final nearby=<(String,double,String)>[];
    final grouped=<String,List<BusLine>>{};
    for(final line in lines){
      if(line.stops.length<2)continue;
      (grouped[_lineKey(line)]??=[]).add(line);
    }
    for(final entry in grouped.entries){
      var closest=double.infinity;var stopName='';
      for(final line in entry.value){
        for(var i=0;i<line.stops.length-1;i++){
          final stop=line.stops[i];
          if(!stop.canBoard)continue;
          final distance=km(origin,stop.point);
          if(distance<closest){closest=distance;stopName=stop.name;}
        }
      }
      if(closest<=1.6){nearby.add((entry.key,closest,stopName));}
    }
    nearby.sort((a,b)=>a.$2.compareTo(b.$2));
    out.writeln('first_vehicle_candidates=${nearby.length}');
    for(final candidate in nearby){
      final key=candidate.$1;
      final own=grouped[key]!;
      var directPairs=0;
      for(final line in own){
        var boards=0;
        for(final stop in line.stops){
          if(stop.canExit&&km(stop.point,target)<=1.6){directPairs+=boards;}
          if(stop.canBoard&&km(origin,stop.point)<=1.6){boards++;}
        }
      }
      final prefix='$key | nearest=${candidate.$3} (${(candidate.$2*1000).round()}m) | sections=${own.length} | direct_pairs=$directPairs';
      try{
        final r=buildFromLines(origin,[target],lines,destinationNames:[destinationName],firstLineKey:key);
        final rides=r.stages.where((stage)=>stage.ride!=null).map((stage)=>stage.ride!).toList();
        final path=rides.map((ride)=>'${ride.ref}: ${ride.stops.first.name} > ${ride.stops.last.name}').join(' | ');
        out.writeln('$prefix | FOUND ${(r.seconds/60).toStringAsFixed(1)}min ${r.km.toStringAsFixed(2)}km | $path');
      }on TransitUnavailable{
        out.writeln('$prefix | NO_CONNECTED_TRIP');
      }
    }
    out.writeln('CITYWAY_TRANSIT_DEBUG END');
    return out.toString();
  }
  static RoadRoute buildOptions(LatLng origin,List<LatLng> destinations,List<BusLine> lines,{List<String> destinationNames=const []}){
    final first=buildFromLines(origin,destinations,lines,destinationNames:destinationNames);
    String lineKey(BusLine l)=>'${l.kind.name}/${l.ref.toLowerCase().trim()}';
    Set<String> keys(RoadRoute r)=>r.stages.where((s)=>s.ride!=null).map((s)=>'${s.ride!.kind.name}/${s.ride!.ref.toLowerCase().trim()}').toSet();
    String signature(RoadRoute r)=>r.stages.where((s)=>s.ride!=null).map((s)=>'${s.ride!.kind.name}/${s.ride!.ref}/${s.ride!.stops.first.point}/${s.ride!.stops.last.point}').join('|');
    final options=<RoadRoute>[];
    RoadRoute? shorterChoice;
    final seen=<String>{signature(first)};
    final seenExclusions=<String>{};
    final pending=<Set<String>>[];
    void enqueue(Set<String> excluded,RoadRoute route){
      for(final key in keys(route)){
        final next={...excluded,key};
        final fingerprint=(next.toList()..sort()).join('|');
        if(seenExclusions.add(fingerprint)){pending.add(next);}
      }
    }
    enqueue({},first);
    if(destinations.length==1&&keys(first).isNotEmpty){
      final shorter=buildFromLines(origin,destinations,lines,destinationNames:destinationNames,distanceWeight:3);
      if(shorter.km+0.4<first.km&&seen.add(signature(shorter))){shorterChoice=shorter;enqueue({},shorter);}
    }
    // Bounded breadth-first search: alternatives themselves can generate new
    // exclusions, so a direct trip can have more than one alternative.
    int attempts=0;
    while(pending.isNotEmpty&&attempts<12&&options.length<6){
      final excluded=pending.removeAt(0);
      attempts++;
      try{
        final candidate=buildFromLines(origin,destinations,lines.where((l)=>!excluded.contains(lineKey(l))).toList(),destinationNames:destinationNames);
        if(keys(candidate).isEmpty||candidate.seconds>first.seconds*1.8+600)continue;
        if(seen.add(signature(candidate))){options.add(candidate);}
        enqueue(excluded,candidate);
      }on Exception{continue;}
    }
    // A walking estimate is a separate choice, not a replacement for
    // the transport itinerary requested by the user.
    if(destinations.length==1&&keys(first).isNotEmpty){
      final target=destinations.single;
      final direct=km(origin,target);
      final meters=direct*1250;
      final minutes=meters/1000/4.5*60;
      if(direct<=4&&minutes*60<first.seconds){
        final name=destinationNames.isEmpty?'Место 1':destinationNames.first;
        options.add(RoadRoute(points:[origin,target],km:meters/1000,seconds:minutes*60,
          schematic:true,instructions:['Пешком около ${meters.round()} м'],stages:[
            JourneyStage(kind:JourneyKind.walk,from:'Моё местоположение',to:name,points:[origin,target],minutes:minutes,meters:meters),
            JourneyStage(kind:JourneyKind.arrival,from:name,to:name,points:[target],minutes:0,meters:0),
          ]));
      }
    }
    options.sort((a,b)=>a.seconds.compareTo(b.seconds));
    // A shorter itinerary can be recommended when its additional time is
    // modest; retain the time-optimized choice for comparison.
    final short=shorterChoice;
    final primary=short!=null&&short.km<=first.km*.8&&short.seconds<=first.seconds*1.25+180?short:first;
    final useShort=identical(primary,short);
    final selectedOptions=<RoadRoute>[if(short!=null)(useShort?first:short),...options.take(short==null?3:2)];
    return RoadRoute(points:primary.points,km:primary.km,seconds:primary.seconds,instructions:primary.instructions,
      schematic:primary.schematic,stages:primary.stages,alternatives:List.unmodifiable(selectedOptions));
  }
  // Search direct trips and trips with up to two transfers. The transfer grid avoids
  // comparing all pairs of stops repeatedly. Time is an estimate, not a timetable.
  static RoadRoute buildFromLines(LatLng origin,List<LatLng> destinations,List<BusLine> lines,{List<String> destinationNames=const [],double distanceWeight=0,String? firstLineKey}){
    if(destinations.isEmpty)throw ArgumentError('Не указано место назначения');
    // Deterministic tie-breaking, independent of the order of OSM relations.
    final directions=lines.where((l)=>l.stops.length>=2).toList()..sort((a,b){
      final kind=a.kind.index.compareTo(b.kind.index);
      if(kind!=0)return kind;
      final ref=a.ref.compareTo(b.ref);
      if(ref!=0)return ref;
      return a.stops.map((s)=>s.point.toString()).join('|').compareTo(b.stops.map((s)=>s.point.toString()).join('|'));
    });
    final prefix=<BusLine,List<double>>{};
    for(final l in directions){
      final v=<double>[0];for(var i=1;i<l.stops.length;i++){v.add(v.last+km(l.stops[i-1].point,l.stops[i].point));}prefix[l]=v;
    }
    double ride(BusLine l,int a,int b)=>(prefix[l]![b]-prefix[l]![a])/l.kind.speed*60+l.kind.wait;
    double walk(double d)=>d*1.25/4.5*60;
    (int,int) cell(LatLng p)=>((p.latitude*400).floor(),(p.longitude*300).floor());
    JourneyKind journeyKind(TransitKind kind)=>switch(kind){TransitKind.bus=>JourneyKind.bus,TransitKind.trolleybus=>JourneyKind.trolleybus,TransitKind.metro=>JourneyKind.metro};
    JourneyRide describe(_Ride r)=>JourneyRide(kind:journeyKind(r.line.kind),ref:r.line.ref,title:r.line.title,
      direction:r.line.stops.last.name,partial:r.line.partial,stops:r.stops.map((s)=>JourneyStop(s.name,s.point)).toList(),
      minutes:ride(r.line,r.from,r.to));
    String normalized(String s)=>s.trim().toLowerCase().replaceAll('ё','е').replaceAll(RegExp(r'\s+'),' ');
    bool sameStop(BusStop a,BusStop b)=>normalized(a.name)==normalized(b.name)&&a.name!='Остановка без названия'&&km(a.point,b.point)<=.08;
    List<JourneyRide> alternatives(_Ride primary){
      final options=<JourneyRide>[];
      final first=primary.stops.first,last=primary.stops.last;
      for(final line in directions){
        if(line.kind!=primary.line.kind||line.ref==primary.line.ref)continue;
        JourneyRide? candidate;
        for(var i=0;i<line.stops.length-1;i++){
          if(!line.stops[i].canBoard||!sameStop(first,line.stops[i]))continue;
          for(var j=i+1;j<line.stops.length;j++){
            if(!line.stops[j].canExit||!sameStop(last,line.stops[j]))continue;
            final option=describe(_Ride(line,i,j));
            if(candidate==null||option.minutes<candidate.minutes){candidate=option;}
          }
        }
        if(candidate!=null)options.add(candidate);
      }
      options.sort((a,b)=>a.minutes.compareTo(b.minutes));
      final seen=<String>{};
      return options.where((o)=>seen.add(o.ref)).toList();
    }
    final points=<LatLng>[origin];final instructions=<String>[];final stages=<JourneyStage>[];
    double seconds=0;var start=origin;var startName='Моё местоположение';
    void walkingStage(LatLng a,LatLng b,String from,String to){
      final d=km(a,b);
      stages.add(JourneyStage(kind:JourneyKind.walk,from:from,to:to,points:[a,b],minutes:walk(d),meters:d*1250));
    }
    void arrival(LatLng p,String name){
      stages.add(JourneyStage(kind:JourneyKind.arrival,from:name,to:name,points:[p],minutes:0,meters:0));
    }
    for(var leg=0;leg<destinations.length;leg++){
      final target=destinations[leg];
      final targetName=leg<destinationNames.length?destinationNames[leg]:'Место ${leg+1}';
      List<_Ride>? best;double bestScore=double.infinity;double bestMinutes=double.infinity;
      // Three rounds = at most three vehicles (two transfers). Within each
      // round scan each directed line in order, using the best previous
      // arrival at a nearby stop. No invented bus edges.
      void consider(List<_Ride> rides,double minutes,double distance){
        final score=minutes+(rides.length-1)*4+distanceWeight*distance;
        if(score<bestScore-1e-8||((score-bestScore).abs()<1e-8&&minutes<bestMinutes)){
          bestScore=score;bestMinutes=minutes;best=rides;
        }
      }
      var previousRound=<(int,int),List<({LatLng point,List<_Ride> rides,double minutes,double distance})>>{};
      for(var round=0;round<3;round++){
        final next=<(int,int),List<({LatLng point,List<_Ride> rides,double minutes,double distance})>>{};
        for(final l in directions){
          if(round==0&&firstLineKey!=null&&_lineKey(l)!=firstLineKey)continue;
          final v=prefix[l]!;
          int? boardIndex;double boardBase=double.infinity;
          double boardMinutes=0,boardDistance=0;
          List<_Ride> boardPath=const [];
          for(var i=0;i<l.stops.length;i++){
            final stop=l.stops[i];
            if(boardIndex!=null&&stop.canExit){
              final traveled=v[i]-v[boardIndex];
              final duration=boardMinutes+traveled/l.kind.speed*60+l.kind.wait;
              final distance=boardDistance+traveled;
              final path=[...boardPath,_Ride(l,boardIndex,i)];
              final endDistance=km(stop.point,target);
              if(endDistance<=1.6){consider(path,duration+walk(endDistance),distance+endDistance*1.25);}
              if(round<2&&duration+distanceWeight*distance<bestScore){
                (next[cell(stop.point)]??=[]).add((point:stop.point,rides:path,minutes:duration,distance:distance));
              }
            }
            if(!stop.canBoard||i==l.stops.length-1)continue;
            double access=double.infinity;double accessDistance=0;List<_Ride> path=const [];
            if(round==0){
              final d=km(start,stop.point);
              if(d<=1.6){access=walk(d);accessDistance=d*1.25;}
            }else{
              final key=cell(stop.point);
              for(var dx=-2;dx<=2;dx++){for(var dy=-2;dy<=2;dy++){
                for(final candidate in previousRound[(key.$1+dx,key.$2+dy)]??const <({LatLng point,List<_Ride> rides,double minutes,double distance})>[]){
                  final last=candidate.rides.last.line;
                  if(last.kind==l.kind&&last.ref==l.ref)continue;
                  final d=km(candidate.point,stop.point);
                  if(d>.45)continue;
                  final cost=candidate.minutes+walk(d);
                  final distance=candidate.distance+d*1.25;
                  if(cost+distanceWeight*distance<access+distanceWeight*accessDistance){access=cost;accessDistance=distance;path=candidate.rides;}
                }
              }}
            }
            final base=access+distanceWeight*accessDistance-v[i]*(60/l.kind.speed+distanceWeight);
            if(base<boardBase){boardBase=base;boardIndex=i;boardPath=path;boardMinutes=access;boardDistance=accessDistance;}
          }
        }
        if(next.isEmpty)break;
        previousRound=next;
      }
      final direct=km(start,target);
      if(best==null&&direct<=1&&firstLineKey==null){
        points.add(target);seconds+=walk(direct)*60;instructions.add('Пешком около ${(direct*1250).round()} м');
        walkingStage(start,target,startName,targetName);arrival(target,targetName);start=target;startName=targetName;continue;
      }
      final chosen=best;
      if(chosen==null)throw const TransitUnavailable();
      var previous=start;var previousName=startName;
      for(final r in chosen){
        final first=r.stops.first,last=r.stops.last;
        instructions.add('Пешком около ${(km(previous,first.point)*1250).round()} м → ${first.name}');
        walkingStage(previous,first.point,previousName,first.name);
        instructions.add('${r.line.title}: ${first.name} → ${last.name} (${r.to-r.from} ${r.line.partial?'известных ост.':'ост.'})');
        final option=describe(r);
        stages.add(JourneyStage(kind:option.kind,from:first.name,to:last.name,points:option.points,
          minutes:option.minutes,meters:(prefix[r.line]![r.to]-prefix[r.line]![r.from])*1000,
          ride:option,alternatives:alternatives(r)));
        points.addAll(option.points);previous=last.point;previousName=last.name;
      }
      instructions.add('Пешком около ${(km(previous,target)*1250).round()} м до места');
      walkingStage(previous,target,previousName,targetName);arrival(target,targetName);
      points.add(target);seconds+=bestMinutes*60;start=target;startName=targetName;
    }
    final distance=stages.fold<double>(0,(total,stage)=>total+stage.meters)/1000.0;
    return RoadRoute(points:points,km:math.max(0.0,distance),seconds:seconds,instructions:instructions,schematic:true,stages:List.unmodifiable(stages));
  }
}
