import 'dart:convert';
import 'package:latlong2/latlong.dart';
import 'aet_catalog.dart';

class MatchedAetStop {
  final String name;
  final LatLng point;
  const MatchedAetStop(this.name,this.point);
}
class MatchedAetSegment {
  final AetDirection direction;
  final List<MatchedAetStop> stops;
  const MatchedAetSegment(this.direction,this.stops);
}
class _StopCandidate {
  final String id;
  final LatLng point;
  final bool platform;
  const _StopCandidate(this.id,this.point,this.platform);
}

/// Match carrier stop names to existing OSM stop locations. Only use
/// geographically unambiguous matches and consecutive carrier stops.
/// These are approximate stop locations, not confirmed platform sides.
class AetStopMatcher {
  static double km(LatLng a,LatLng b)=>
    const Distance(roundResult:false,calculator:Haversine()).distance(a,b)/1000;
  static String normalize(String value){
    var s=value.toLowerCase();
    const replacements={'ё':'е','ә':'а','ғ':'г','қ':'к','ң':'н','ө':'о','ұ':'у','ү':'у','і':'и','һ':'х'};
    for(final e in replacements.entries){s=s.replaceAll(e.key,e.value);}
    s=s.replaceAll(RegExp(r'[^a-zа-я0-9]+'),' ').trim();
    s=' $s ';
    for(final phrase in ['к си','д лы','ш а','ы а','ул','улица','проспект','пр','данг','кошеси','мкр']){
      s=s.replaceAll(' $phrase ',' ');
    }
    return s.replaceAll(' ','');
  }
  static String routeKey(String kind,String ref)=>'$kind/${ref.trim().toLowerCase()}';
  static List<Map> _elements(String? raw){
    if(raw==null)return [];
    try{return ((jsonDecode(raw) as Map)['elements'] as List).whereType<Map>().toList();}
    catch(_){return [];}
  }
  static List<MatchedAetSegment> match({
    required String? routeRaw,
    String? stopRaw,
    required List<AetDirection> official,
  }){
    final routeElements=_elements(routeRaw);
    final nodes=<String,Map>{};
    for(final e in [..._elements(stopRaw),...routeElements]){
      if(e['type']=='node'||e['type']=='way'){
        nodes['${e['type']}/${e['id']}']=e;
      }
    }
    final members=<String,Set<String>>{};
    final parents=<String,Map>{};
    for(final e in routeElements){
      final t=e['tags'] as Map? ?? {};
      if(t['type']!='route_master')continue;
      for(final m in (e['members'] as List? ?? []).whereType<Map>()){
        if(m['type']=='relation'){parents[m['ref'].toString()]=t;}
      }
    }
    for(final e in routeElements){
      if(e['type']!='relation')continue;
      final t=e['tags'] as Map? ?? {};
      if(t['type']=='route_master')continue;
      final master=parents[e['id'].toString()]??{};
      final kind=(t['route']??master['route_master']??'').toString();
      final ref=(t['ref']??master['ref']??'').toString();
      if(!['bus','trolleybus'].contains(kind)||ref.isEmpty)continue;
      final set=members.putIfAbsent(routeKey(kind,ref),()=> <String>{});
      for(final m in (e['members'] as List? ?? []).whereType<Map>()){
        final id='${m['type']}/${m['ref']}';
        if(nodes.containsKey(id)){set.add(id);}
      }
    }
    final index=<String,Map<String,_StopCandidate>>{};
    for(final entry in nodes.entries){
      final e=entry.value;
      final t=e['tags'] as Map? ?? {};
      if(t['highway']!='bus_stop'&&
        !['platform','stop_position','station'].contains(t['public_transport']))continue;
      if(t['bus']=='no'&&t['trolleybus']!='yes')continue;
      if(t['subway']=='yes'&&t['bus']!='yes'&&t['trolleybus']!='yes')continue;
      final lat=e['lat']??e['center']?['lat'],lon=e['lon']??e['center']?['lon'];
      if(lat is! num||lon is! num||!lat.isFinite||!lon.isFinite||
        lat.abs()>90||lon.abs()>180)continue;
      final candidate=_StopCandidate(entry.key,LatLng(lat.toDouble(),lon.toDouble()),
        t['public_transport']=='platform'||t['highway']=='bus_stop');
      for(final key in ['name','name:ru','name:kk','name:en','official_name','official_name:ru','official_name:kk','old_name']){
        final name=normalize((t[key]??'').toString());
        if(name.length<4)continue;
        (index[name]??={})[entry.key]=candidate;
      }
    }
    _StopCandidate? locate(String name,Set<String> routeMembers){
      final all=index[normalize(name)]?.values.toList()??[];
      if(all.isEmpty)return null;
      final own=all.where((s)=>routeMembers.contains(s.id)).toList();
      final candidates=own.isNotEmpty?own:all;
      // Refuse an ambiguous name if candidate locations are farther apart
      // than 100 m. Multiple representations of one stop are acceptable.
      for(var i=0;i<candidates.length;i++){
        for(var j=i+1;j<candidates.length;j++){
          if(km(candidates[i].point,candidates[j].point)>.1)return null;
        }
      }
      candidates.sort((a,b){
        if(a.platform!=b.platform)return a.platform?-1:1;
        return a.id.compareTo(b.id);
      });
      return candidates.first;
    }
    final result=<MatchedAetSegment>[];
    for(final direction in official){
      if(!['bus','trolleybus'].contains(direction.kind))continue;
      final own=members[routeKey(direction.kind,direction.ref)]??<String>{};
      final current=<MatchedAetStop>[];
      void flush(){
        if(current.length>=2){result.add(MatchedAetSegment(direction,List.unmodifiable(current)));}
        current.clear();
      }
      for(final name in direction.stops){
        final candidate=locate(name,own);
        if(candidate==null){flush();continue;}
        if(current.isNotEmpty){
          final d=km(current.last.point,candidate.point);
          // Never skip an unlocated stop or link geographically implausible
          // neighbors. Do not use two names at the same location as a ride.
          if(d>1.8||d<.02){flush();}
        }
        current.add(MatchedAetStop(name,candidate.point));
      }
      flush();
    }
    return result;
  }
}
