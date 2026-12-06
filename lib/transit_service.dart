import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'route_service.dart';

class BusStop {
  final String name;
  final LatLng point;
  const BusStop(this.name, this.point);
}
class BusLine {
  final String ref, name;
  final List<BusStop> stops;
  const BusLine(this.ref, this.name, this.stops);
}
class _Ride {
  final BusLine line;
  final int from, to;
  const _Ride(this.line, this.from, this.to);
  List<BusStop> get stops => line.stops.sublist(from, to + 1);
}
class TransitService {
  static const _cache = 'cityway_bus_osm_v1';
  static const _query = '[out:json][timeout:50];rel["type"="route"]["route"="bus"](43.10,76.70,43.43,77.18)->.routes;.routes out body;(node(r.routes);way(r.routes:"platform");way(r.routes:"platform_entry_only");way(r.routes:"platform_exit_only"););out center;';
  static List<BusLine>? _lines;
  static double km(LatLng a, LatLng b) => const Distance().as(LengthUnit.Kilometer,a,b);
  static List<BusLine> parse(String raw) {
    final elements=(jsonDecode(raw)['elements'] as List).cast<Map>();
    final nodes=<String,Map>{for(final e in elements) '${e['type']}/${e['id']}':e};
    final lines=<BusLine>[];
    for(final e in elements){
      final tags=e['tags'] as Map? ?? {};
      if(e['type']!='relation'||tags['route']!='bus'||tags['ref']==null)continue;
      final stops=<BusStop>[];
      for(final m in (e['members'] as List? ?? [])){
        final role=(m['role']??'').toString();
        if(!role.startsWith('stop')&&!role.startsWith('platform'))continue;
        final n=nodes['${m['type']}/${m['ref']}'];
        if(n==null)continue;
        final lat=n['lat']??n['center']?['lat']; final lon=n['lon']??n['center']?['lon'];
        if(lat is! num||lon is! num)continue;
        final p=LatLng(lat.toDouble(),lon.toDouble());
        final t=n['tags'] as Map? ?? {};
        final name=(t['name:ru']??t['name']??'Остановка без названия').toString();
        if(stops.isNotEmpty && km(stops.last.point,p)<0.075){
          if(stops.last.name=='Остановка без названия')stops[stops.length-1]=BusStop(name,p);
          continue;
        }
        stops.add(BusStop(name,p));
      }
      if(stops.length>=2)lines.add(BusLine(tags['ref'].toString(),(tags['name:ru']??tags['name']??tags['ref']).toString(),stops));
    }
    lines.sort((a,b){final x=int.tryParse(a.ref),y=int.tryParse(b.ref);return x!=null&&y!=null?x.compareTo(y):a.ref.compareTo(b.ref);});
    return lines;
  }
  static Future<List<BusLine>> load({bool refresh=false}) async {
    if(!refresh && _lines!=null)return _lines!;
    final prefs=await SharedPreferences.getInstance();
    final cached=prefs.getString(_cache);
    if(!refresh&&cached!=null){try{final v=parse(cached);if(v.isNotEmpty)return _lines=v;}catch(_){}}
    try{
      final res=await http.post(Uri.parse('https://overpass-api.de/api/interpreter'),headers:{'User-Agent':'CityWay educational prototype/0.2'},body:{'data':_query}).timeout(const Duration(seconds:75));
      if(res.statusCode!=200)throw Exception('HTTP ${res.statusCode}');
      final result=parse(res.body);if(result.isEmpty)throw Exception('Нет транспортных данных');
      await prefs.setString(_cache,res.body);return _lines=result;
    }catch(e){if(!refresh&&cached!=null){final v=parse(cached);if(v.isNotEmpty)return _lines=v;}rethrow;}
  }
  static Future<RoadRoute> build(LatLng origin,List<LatLng> destinations) async {
    final lines=await load();final prefix=<BusLine,List<double>>{for(final l in lines) l: [0.0]};
    for(final l in lines){final v=prefix[l]!;for(var i=1;i<l.stops.length;i++){v.add(v.last+km(l.stops[i-1].point,l.stops[i].point));}}
    final points=<LatLng>[origin];final instructions=<String>[];double seconds=0;var start=origin;
    for(final target in destinations){
      List<_Ride>? best;double bestScore=double.infinity;
      // Limit walking access to 1 km; allow up to one transfer within 250 m.
      final board=<({BusLine line,int index,double walk})>[];final exit=<({BusLine line,int index,double walk})>[];
      for(final l in lines){for(var i=0;i<l.stops.length;i++){
        final a=km(start,l.stops[i].point),b=km(target,l.stops[i].point);
        if(a<=1&&i<l.stops.length-1)board.add((line:l,index:i,walk:a));
        if(b<=1&&i>0)exit.add((line:l,index:i,walk:b));
      }}
      board.sort((a,b)=>a.walk.compareTo(b.walk));exit.sort((a,b)=>a.walk.compareTo(b.walk));
      double rideKm(BusLine l,int a,int b)=>prefix[l]![b]-prefix[l]![a];
      for(final a in board.take(35)){for(final b in exit.take(35)){
        final walk=a.walk+b.walk;
        if(identical(a.line,b.line)&&a.index<b.index){final score=walk/4.5*60+rideKm(a.line,a.index,b.index)/18*60+8;if(score<bestScore){bestScore=score;best=[_Ride(a.line,a.index,b.index)];}continue;}
        if(identical(a.line,b.line))continue;
        for(var i=a.index+1;i<a.line.stops.length;i++){
          for(var j=0;j<b.index;j++){
            final transfer=km(a.line.stops[i].point,b.line.stops[j].point);if(transfer>0.25)continue;
            final score=(walk+transfer)/4.5*60+(rideKm(a.line,a.index,i)+rideKm(b.line,j,b.index))/18*60+16;
            if(score<bestScore){bestScore=score;best=[_Ride(a.line,a.index,i),_Ride(b.line,j,b.index)];}
          }
        }
      }}
      if(best==null){
        if(km(start,target)<=1){final d=km(start,target);points.add(target);seconds+=d/4.5*3600;instructions.add('Пешком около ${(d*1000).round()} м');start=target;continue;}
        throw Exception('По доступным данным OSM не найден автобус с максимум одной пересадкой. Попробуйте другой способ передвижения.');
      }
      var previous=start;
      for(final r in best){final first=r.stops.first,last=r.stops.last;
        instructions.add('Пешком около ${(km(previous,first.point)*1000).round()} м → ${first.name}');
        instructions.add('Автобус №${r.line.ref}: ${first.name} → ${last.name} (${r.to-r.from} ост.)');
        points.addAll(r.stops.map((s)=>s.point));previous=last.point;
      }
      instructions.add('Пешком около ${(km(previous,target)*1000).round()} м до места');
      points.add(target);seconds+=bestScore*60;start=target;
    }
    // Distance from schematic segments, not a street-level route.
    double distance=0;for(var i=1;i<points.length;i++){distance+=km(points[i-1],points[i]);}
    return RoadRoute(points:points,km:distance,seconds:seconds,instructions:instructions,schematic:true);
  }
}
