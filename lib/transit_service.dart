import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'route_service.dart';

enum TransitKind { bus, trolleybus, metro }
extension TransitKindLabel on TransitKind {
  String get label=>switch(this){TransitKind.bus=>'Автобус',TransitKind.trolleybus=>'Троллейбус',TransitKind.metro=>'Метро'};
  double get speed=>switch(this){TransitKind.bus=>18,TransitKind.trolleybus=>16,TransitKind.metro=>32};
  double get wait=>this==TransitKind.metro?6:8;
}
class BusStop {
  final String name;
  final LatLng point;
  final bool canBoard,canExit;
  const BusStop(this.name,this.point,{this.canBoard=true,this.canExit=true});
}
class BusLine {
  final String ref,name;
  final List<BusStop> stops;
  final TransitKind kind;
  const BusLine(this.ref,this.name,this.stops,{this.kind=TransitKind.bus});
  String get title=>kind==TransitKind.metro?'Метро · $ref':'${kind.label} №$ref';
}
class _Ride {
  final BusLine line;
  final int from,to;
  const _Ride(this.line,this.from,this.to);
  List<BusStop> get stops=>line.stops.sublist(from,to+1);
}
class TransitService {
  static const _cache='cityway_transit_osm_v2';
  static const _oldCache='cityway_bus_osm_v1';
  static const _query=r'[out:json][timeout:50];rel["type"="route"]["route"~"^(bus|trolleybus|subway)$"](43.10,76.70,43.43,77.18)->.routes;.routes out body;(node(r.routes);way(r.routes:"platform");way(r.routes:"platform_entry_only");way(r.routes:"platform_exit_only"););out center;';
  static List<BusLine>? _lines;
  static bool stale=false;
  static DateTime? updatedAt;
  // Station order verified against operator and city announcement, 2026-12-02.
  // Coordinates and routable directions come from OSM rather than invented points.
  static const metroStations=['Райымбек батыра','Жибек Жолы','Алмалы','Абая','Байконур','Театр имени Мухтара Ауэзова','Алатау','Сайран','Москва','Сарыарка','Бауыржан Момышулы','Калкаман'];
  static double km(LatLng a,LatLng b)=>const Distance().as(LengthUnit.Kilometer,a,b);
  static List<BusLine> parse(String raw){
    final elements=(jsonDecode(raw)['elements'] as List).cast<Map>();
    final nodes=<String,Map>{for(final e in elements) '${e['type']}/${e['id']}':e};
    final lines=<BusLine>[];
    for(final e in elements){
      final tags=e['tags'] as Map? ?? {};
      final kind=switch(tags['route']){'bus'=>TransitKind.bus,'trolleybus'=>TransitKind.trolleybus,'subway'=>TransitKind.metro,_=>null};
      if(e['type']!='relation'||kind==null)continue;
      final ref=(tags['ref']??(kind==TransitKind.metro?'A':'')).toString();
      if(ref.isEmpty)continue;
      final stops=<BusStop>[];
      for(final m in (e['members'] as List? ?? [])){
        final role=(m['role']??'').toString();
        if(!role.startsWith('stop')&&!role.startsWith('platform'))continue;
        final n=nodes['${m['type']}/${m['ref']}'];if(n==null)continue;
        final lat=n['lat']??n['center']?['lat'],lon=n['lon']??n['center']?['lon'];
        if(lat is! num||lon is! num)continue;
        final p=LatLng(lat.toDouble(),lon.toDouble());
        final t=n['tags'] as Map? ?? {};
        final name=(t['name:ru']??t['name']??'Остановка без названия').toString();
        final stop=BusStop(name,p,canBoard:!role.endsWith('exit_only'),canExit:!role.endsWith('entry_only'));
        if(stops.isNotEmpty&&km(stops.last.point,p)<0.075){
          final prev=stops.last;
          stops[stops.length-1]=BusStop(prev.name=='Остановка без названия'?name:prev.name,prev.point,
            canBoard:prev.canBoard&&stop.canBoard,canExit:prev.canExit&&stop.canExit);
          continue;
        }
        stops.add(stop);
      }
      if(stops.length>=2)lines.add(BusLine(ref,(tags['name:ru']??tags['name']??ref).toString(),stops,kind:kind));
    }
    lines.sort((a,b){final k=a.kind.index.compareTo(b.kind.index);if(k!=0)return k;final x=int.tryParse(a.ref),y=int.tryParse(b.ref);return x!=null&&y!=null?x.compareTo(y):a.ref.compareTo(b.ref);});
    return lines;
  }
  static List<BusLine>? _tryParse(String? raw){
    if(raw==null)return null;
    try{final v=parse(raw);return v.isEmpty?null:v;}catch(_){return null;}
  }
  static Future<List<BusLine>> load({bool refresh=false}) async{
    if(!refresh&&_lines!=null)return _lines!;
    final prefs=await SharedPreferences.getInstance();
    final cached=_tryParse(prefs.getString(_cache));
    final old=_tryParse(prefs.getString(_oldCache));
    updatedAt=DateTime.tryParse(prefs.getString('${_cache}_time')??'');
    if(!refresh&&cached!=null){stale=updatedAt==null||DateTime.now().difference(updatedAt!)>const Duration(days:7);return _lines=cached;}
    try{
      final res=await http.post(Uri.parse('https://overpass-api.de/api/interpreter'),headers:{'User-Agent':'CityWay educational prototype/0.4'},body:{'data':_query}).timeout(const Duration(seconds:75));
      if(res.statusCode!=200)throw Exception('HTTP ${res.statusCode}');
      final result=await compute(parse,res.body);if(result.isEmpty)throw Exception('Нет транспортных данных');
      await prefs.setString(_cache,res.body);updatedAt=DateTime.now();await prefs.setString('${_cache}_time',updatedAt!.toIso8601String());
      stale=false;return _lines=result;
    }catch(_){
      final fallback=_lines??cached??old;
      if(fallback!=null&&fallback.isNotEmpty){stale=true;return _lines=fallback;}
      rethrow;
    }
  }
  static Future<RoadRoute> build(LatLng origin,List<LatLng> destinations,{List<String> destinationNames=const []}) async{
    final lines=await load();
    return compute(_calculate,(origin:origin,destinations:destinations,lines:lines,names:destinationNames));
  }
  static RoadRoute _calculate(({LatLng origin,List<LatLng> destinations,List<BusLine> lines,List<String> names}) args)=>buildFromLines(args.origin,args.destinations,args.lines,destinationNames:args.names);
  // Search direct trips and trips with one transfer. The transfer grid avoids
  // comparing all pairs of stops repeatedly. Time is an estimate, not a timetable.
  static RoadRoute buildFromLines(LatLng origin,List<LatLng> destinations,List<BusLine> lines,{List<String> destinationNames=const []}){
    final prefix=<BusLine,List<double>>{};
    for(final l in lines){
      final v=<double>[0];for(var i=1;i<l.stops.length;i++){v.add(v.last+km(l.stops[i-1].point,l.stops[i].point));}prefix[l]=v;
    }
    double ride(BusLine l,int a,int b)=>(prefix[l]![b]-prefix[l]![a])/l.kind.speed*60+l.kind.wait;
    double walk(double d)=>d*1.25/4.5*60;
    (int,int) cell(LatLng p)=>((p.latitude*400).floor(),(p.longitude*300).floor());
    JourneyKind journeyKind(TransitKind kind)=>switch(kind){TransitKind.bus=>JourneyKind.bus,TransitKind.trolleybus=>JourneyKind.trolleybus,TransitKind.metro=>JourneyKind.metro};
    JourneyRide describe(_Ride r)=>JourneyRide(kind:journeyKind(r.line.kind),ref:r.line.ref,title:r.line.title,
      direction:r.line.stops.last.name,stops:r.stops.map((s)=>JourneyStop(s.name,s.point)).toList(),
      minutes:ride(r.line,r.from,r.to));
    String normalized(String s)=>s.trim().toLowerCase().replaceAll('ё','е').replaceAll(RegExp(r'\s+'),' ');
    bool sameStop(BusStop a,BusStop b)=>normalized(a.name)==normalized(b.name)&&a.name!='Остановка без названия'&&km(a.point,b.point)<=.08;
    List<JourneyRide> alternatives(_Ride primary){
      final options=<JourneyRide>[];
      final first=primary.stops.first,last=primary.stops.last;
      for(final line in lines){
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
      return options.where((o)=>seen.add(o.ref)).take(4).toList();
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
      List<_Ride>? best;double bestScore=double.infinity;
      final board=<({BusLine line,int index,double distance})>[],exit=<({BusLine line,int index,double distance})>[];
      for(final l in lines){for(var i=0;i<l.stops.length;i++){
        final stop=l.stops[i],a=km(start,l.stops[i].point),b=km(target,l.stops[i].point);
        if(a<=1&&i<l.stops.length-1&&stop.canBoard)board.add((line:l,index:i,distance:a));
        if(b<=1&&i>0&&stop.canExit)exit.add((line:l,index:i,distance:b));
      }}
      board.sort((a,b)=>a.distance.compareTo(b.distance));exit.sort((a,b)=>a.distance.compareTo(b.distance));
      final boards=board.take(60).toList(),exits=exit.take(60).toList();
      for(final a in boards){for(final b in exits){
        if(identical(a.line,b.line)&&a.index<b.index){
          final score=walk(a.distance+b.distance)+ride(a.line,a.index,b.index);
          if(score<bestScore){bestScore=score;best=[_Ride(a.line,a.index,b.index)];}
        }
      }}
      final grid=< (int,int),List<({BusLine line,int from,int to,double score})>>{};
      for(final b in exits){for(var j=0;j<b.index;j++){
        if(!b.line.stops[j].canBoard)continue;
        final key=cell(b.line.stops[j].point);
        (grid[key]??=[]).add((line:b.line,from:j,to:b.index,score:ride(b.line,j,b.index)+walk(b.distance)));
      }}
      for(final a in boards){for(var i=a.index+1;i<a.line.stops.length;i++){
        if(!a.line.stops[i].canExit)continue;
        final cost=walk(a.distance)+ride(a.line,a.index,i);
        if(cost>=bestScore)continue;
        final point=a.line.stops[i].point,key=cell(point);
        for(var dx=-2;dx<=2;dx++){for(var dy=-2;dy<=2;dy++){
          for(final b in grid[(key.$1+dx,key.$2+dy)]??const <({BusLine line,int from,int to,double score})>[]){
            if(identical(a.line,b.line))continue;
            final transfer=km(point,b.line.stops[b.from].point);
            if(transfer>0.25)continue;
            final score=cost+walk(transfer)+b.score;
            if(score<bestScore){bestScore=score;best=[_Ride(a.line,a.index,i),_Ride(b.line,b.from,b.to)];}
          }
        }}
      }}
      final direct=km(start,target);
      if(direct<=1&&(best==null||walk(direct)<=bestScore)){
        points.add(target);seconds+=walk(direct)*60;instructions.add('Пешком около ${(direct*1250).round()} м');
        walkingStage(start,target,startName,targetName);arrival(target,targetName);start=target;startName=targetName;continue;
      }
      if(best==null)throw Exception('Не найден маршрут по доступным данным OSM (до одной пересадки). Попробуйте другой транспорт.');
      var previous=start;var previousName=startName;
      for(final r in best){
        final first=r.stops.first,last=r.stops.last;
        instructions.add('Пешком около ${(km(previous,first.point)*1250).round()} м → ${first.name}');
        walkingStage(previous,first.point,previousName,first.name);
        instructions.add('${r.line.title}: ${first.name} → ${last.name} (${r.to-r.from} ост.)');
        final option=describe(r);
        stages.add(JourneyStage(kind:option.kind,from:first.name,to:last.name,points:option.points,
          minutes:option.minutes,meters:(prefix[r.line]![r.to]-prefix[r.line]![r.from])*1000,
          ride:option,alternatives:alternatives(r)));
        points.addAll(option.points);previous=last.point;previousName=last.name;
      }
      instructions.add('Пешком около ${(km(previous,target)*1250).round()} м до места');
      walkingStage(previous,target,previousName,targetName);arrival(target,targetName);
      points.add(target);seconds+=bestScore*60;start=target;startName=targetName;
    }
    double distance=0;for(var i=1;i<points.length;i++){distance+=km(points[i-1],points[i]);}
    return RoadRoute(points:points,km:math.max(0.0,distance),seconds:seconds,instructions:instructions,schematic:true,stages:List.unmodifiable(stages));
  }
}
