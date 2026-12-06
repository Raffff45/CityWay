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
/// geographically unambiguous anchors in carrier order. A short run of
/// unnamed-coordinate stops can be omitted from the schematic geometry.
/// These are approximate stop locations, not confirmed platform sides.
class AetStopMatcher {
  static double km(LatLng a,LatLng b)=>
    const Distance(roundResult:false,calculator:Haversine()).distance(a,b)/1000;
  static String _words(String value){
    var s=value.toLowerCase();
    const replacements={'ё':'е','ә':'а','ғ':'г','қ':'к','ң':'н','ө':'о','ұ':'у','ү':'у','і':'и','һ':'х'};
    for(final e in replacements.entries){s=s.replaceAll(e.key,e.value);}
    s=s.replaceAll(RegExp(r'[^a-zа-я0-9]+'),' ').trim();
    s=' $s ';
    for(final phrase in ['к си','д лы','ш а','ы а','ул','улица','проспект','пр','данг','кошеси','мкр','дангылы','микрорайон','киылысы','косеси']){
      s=s.replaceAll(' $phrase ',' ');
    }
    return s.trim();
  }
  static String normalize(String value)=>_words(value).replaceAll(' ','');
  // Russian street names frequently use a genitive ending in OSM and
  // a nominative ending in the carrier list. Exact names still win.
  static String _variant(String value){
    const endings={'ского':'ский','цкого':'цкий','овой':'ова','ова':'ов','ева':'ев','ина':'ин','ына':'ын'};
    return _words(value).split(' ').map((word){
      for(final e in endings.entries){
        if(word.length>=e.key.length+3&&word.endsWith(e.key)){
          return word.substring(0,word.length-e.key.length)+e.value;
        }
      }
      return word;
    }).join();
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
    final variants=<String,Map<String,_StopCandidate>>{};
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
      for(final key in ['name','name:ru','name:kk','name:en','official_name','official_name:ru','official_name:kk','old_name','alt_name','alt_name:ru','alt_name:kk','short_name','short_name:ru','short_name:kk']){
        for(final alias in (t[key]??'').toString().split(';')){
          final name=normalize(alias);
          if(name.length>=4){(index[name]??={})[entry.key]=candidate;}
          final variant=_variant(alias);
          if(variant.length>=4){(variants[variant]??={})[entry.key]=candidate;}
        }
      }
    }
    List<_StopCandidate> lookup(String name)=>
      (index[normalize(name)]??variants[_variant(name)])?.values.toList()??<_StopCandidate>[];
    List<_StopCandidate> candidatesFor(String name,Set<String> routeMembers){
      final all=lookup(name);
      final own=all.where((s)=>routeMembers.contains(s.id)).toList();
      return own.isNotEmpty?own:all;
    }
    _StopCandidate? locate(List<_StopCandidate> candidates){
      if(candidates.isEmpty)return null;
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
      final candidates=direction.stops.map((name)=>candidatesFor(name,own)).toList();
      final picks=candidates.map(locate).toList();
      // Resolve a repeated name only between two already located neighbors.
      // If several distinct sites remain possible, keep the gap.
      for(var i=1;i<picks.length-1;i++){
        if(picks[i]!=null)continue;
        final before=picks[i-1],after=picks[i+1];
        if(before==null||after==null)continue;
        final nearby=candidates[i].where((candidate){
          final a=km(before.point,candidate.point),b=km(after.point,candidate.point);
          return a>=.02&&a<=1.8&&b>=.02&&b<=1.8;
        }).toList();
        picks[i]=locate(nearby);
      }
      // Carrier intersection names often differ from a platform's single
      // street name. Only try component names when full-name matching found
      // nothing. Require nearby already matched adjacent stops and a unique
      // geographic cluster. Limit propagation to two passes.
      for(var pass=0;pass<2;pass++){
        final prior=List<_StopCandidate?>.of(picks);
        for(var i=0;i<picks.length;i++){
          if(picks[i]!=null||candidates[i].isNotEmpty)continue;
          final name=direction.stops[i];
          if(!name.contains('/'))continue;
          final anchors=<_StopCandidate>[
            if(i>0&&prior[i-1]!=null)prior[i-1]!,
            if(i+1<prior.length&&prior[i+1]!=null)prior[i+1]!,
          ];
          if(anchors.isEmpty)continue;
          final byId=<String,_StopCandidate>{};
          for(final part in name.split('/')){
            for(final candidate in lookup(part)){
              if(anchors.every((anchor){
                final d=km(anchor.point,candidate.point);
                return d>=.05&&d<=.85;
              })){byId[candidate.id]=candidate;}
            }
          }
          picks[i]=locate(byId.values.toList());
        }
      }
      var previousIndex=-1;
      for(var i=0;i<direction.stops.length;i++){
        final name=direction.stops[i];
        final candidate=picks[i];
        if(candidate==null){
          // Ambiguous coordinates are not safe anchors. Only skip stops
          // for which the index has no candidate at all.
          if(candidates[i].isNotEmpty){flush();}
          continue;
        }
        if(current.isNotEmpty){
          final missing=i-previousIndex-1;
          final d=km(current.last.point,candidate.point);
          final limit=missing==0?1.8:.9*(missing+1);
          // The carrier confirms the ordering, but intermediate coordinates
          // are unknown. Bound the gap and keep the geometry schematic.
          if(missing>2||d>limit||d<.02){flush();}
        }
        current.add(MatchedAetStop(name,candidate.point));
        previousIndex=i;
      }
      flush();
    }
    return result;
  }
}
