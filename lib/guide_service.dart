import 'package:latlong2/latlong.dart';
import 'route_service.dart';

const guideCategories = ['Рестораны','Кофе','Культура','Парки','Магазины','Отдых','Места'];

class GuideOption {
  final String id, name, category;
  final LatLng point;
  final bool favorite, visited;
  const GuideOption(this.id,this.name,this.category,this.point,{this.favorite=false,this.visited=false});
}

class GuideConfig {
  final int budget, hours, startMinutes, maxStops;
  final RouteMode mode;
  final bool onlyNew, preferFavorites;
  final String? tripDate;
  static String? validDate(Object? input){
    if(input is! String||!RegExp(r'^\d{4}-\d{2}-\d{2}({this.budget=15000,this.hours=6,this.startMinutes=540,this.maxStops=5,
    this.mode=RouteMode.walking,this.onlyNew=false,this.preferFavorites=true,this.tripDate});
  factory GuideConfig.fromJson(Map<String,dynamic> data) {
    int number(String key,int fallback,int min,int max) {
      final value=data[key];
      return value is num?value.toInt().clamp(min,max).toInt():fallback;
    }
    final h=number('hours',6,2,12);
    return GuideConfig(
      budget:number('budget',15000,0,50000),hours:h,startMinutes:number('startMinutes',540,0,1439),
      maxStops:number('maxStops',5,1,8),
      mode:RouteMode.values.firstWhere((m)=>m.name==data['mode'],orElse:()=>RouteMode.walking),
      onlyNew:data['onlyNew']==true,preferFavorites:data['preferFavorites']!=false,tripDate:validDate(data['tripDate']),
    );
  }
  Map<String,dynamic> toJson()=>{'budget':budget,'hours':hours,'startMinutes':startMinutes,
    'maxStops':maxStops,'mode':mode.name,'onlyNew':onlyNew,'preferFavorites':preferFavorites,'tripDate':tripDate};
}

class GuideVisit {
  final GuideOption place;
  final int arrival, departure, travelMinutes, cost;
  const GuideVisit(this.place,this.arrival,this.departure,this.travelMinutes,this.cost);
}
class GuidePlan {
  final List<GuideOption> stops;
  final int estimatedCost, estimatedMinutes;
  final List<GuideVisit> visits;
  const GuidePlan(this.stops,this.estimatedCost,this.estimatedMinutes,{this.visits=const []});
}
class GuideService {
  // Illustrative allowances, not actual prices or opening hours.
  static int cost(String category)=>switch(category){'Рестораны'=>4500,'Кофе'=>2000,'Культура'=>2000,'Отдых'=>3500,'Магазины'=>3000,_=>0};
  static int visit(String category)=>switch(category){'Рестораны'=>60,'Кофе'=>35,'Культура'=>60,'Отдых'=>75,'Магазины'=>35,_=>40};

  static int travel(LatLng from,LatLng to,RouteMode mode){
    final d=(const Distance(roundResult:false).distance(from,to)/1000.0);
    final speed=switch(mode){RouteMode.walking=>4.0,RouteMode.driving=>22.0,RouteMode.bus=>15.0};
    if(d<0.05)return 0;
    return (d*1.35/speed*60).ceil()+(mode==RouteMode.bus?12:mode==RouteMode.driving?5:0);
  }

  static GuidePlan estimate({required List<GuideOption> stops,required LatLng origin,required RouteMode mode,int startMinutes=540}){
    int time=0,spend=0;var current=origin;
    final visits=<GuideVisit>[];
    for(final p in stops){
      final t=travel(current,p.point,mode);final c=cost(p.category);
      final arrival=startMinutes+time+t;
      time+=t+visit(p.category);spend+=c;
      visits.add(GuideVisit(p,arrival,startMinutes+time,t,c));
      current=p.point;
    }
    return GuidePlan(List.unmodifiable(stops),spend,time,visits:List.unmodifiable(visits));
  }

  static GuidePlan build({required List<GuideOption> catalog,required LatLng origin,
    required Set<String> interests,required int budget,required int minutes,required RouteMode mode,
    int maxStops=8,int startMinutes=540,bool onlyNew=false,bool preferFavorites=true,
    Set<String> exclude=const {}}){
    final candidates=catalog.where((p)=>interests.contains(p.category)&&(!onlyNew||!p.visited)&&!exclude.contains(p.id)).toList();
    candidates.sort((a,b)=>a.id.compareTo(b.id));
    final selected=<GuideOption>[];final covered=<String>{};int spend=0,time=0;var current=origin;
    while(selected.length<maxStops.clamp(1,8)){
      GuideOption? best;double bestScore=-double.infinity;int bestTime=0;
      for(final p in candidates){
        final t=travel(current,p.point,mode)+visit(p.category);
        if(spend+cost(p.category)>budget||time+t>minutes)continue;
        final score=(covered.contains(p.category)?0:50)+(preferFavorites&&p.favorite?16:0)+(p.visited?0:8)-travel(current,p.point,mode)*1.3;
        if(score>bestScore){best=p;bestScore=score;bestTime=t;}
      }
      if(best==null)break;
      final chosen=best;
      selected.add(chosen);covered.add(chosen.category);spend+=cost(chosen.category);time+=bestTime;current=chosen.point;
      candidates.removeWhere((p)=>p.id==chosen.id||(p.name==chosen.name&&const Distance(roundResult:false).distance(p.point,chosen.point)<100));
    }
    return estimate(stops:selected,origin:origin,mode:mode,startMinutes:startMinutes);
  }
}
).hasMatch(input))return null;
    final date=DateTime.tryParse(input);
    return date!=null&&date.toIso8601String().split('T').first==input?input:null;
  }
  const GuideConfig({this.budget=15000,this.hours=6,this.startMinutes=540,this.maxStops=5,
    this.mode=RouteMode.walking,this.onlyNew=false,this.preferFavorites=true});
  factory GuideConfig.fromJson(Map<String,dynamic> data) {
    int number(String key,int fallback,int min,int max) {
      final value=data[key];
      return value is num?value.toInt().clamp(min,max).toInt():fallback;
    }
    final h=number('hours',6,2,12);
    return GuideConfig(
      budget:number('budget',15000,0,50000),hours:h,startMinutes:number('startMinutes',540,0,1439),
      maxStops:number('maxStops',5,1,8),
      mode:RouteMode.values.firstWhere((m)=>m.name==data['mode'],orElse:()=>RouteMode.walking),
      onlyNew:data['onlyNew']==true,preferFavorites:data['preferFavorites']!=false,
    );
  }
  Map<String,dynamic> toJson()=>{'budget':budget,'hours':hours,'startMinutes':startMinutes,
    'maxStops':maxStops,'mode':mode.name,'onlyNew':onlyNew,'preferFavorites':preferFavorites};
}

class GuideVisit {
  final GuideOption place;
  final int arrival, departure, travelMinutes, cost;
  const GuideVisit(this.place,this.arrival,this.departure,this.travelMinutes,this.cost);
}
class GuidePlan {
  final List<GuideOption> stops;
  final int estimatedCost, estimatedMinutes;
  final List<GuideVisit> visits;
  const GuidePlan(this.stops,this.estimatedCost,this.estimatedMinutes,{this.visits=const []});
}
class GuideService {
  // Illustrative allowances, not actual prices or opening hours.
  static int cost(String category)=>switch(category){'Рестораны'=>4500,'Кофе'=>2000,'Культура'=>2000,'Отдых'=>3500,'Магазины'=>3000,_=>0};
  static int visit(String category)=>switch(category){'Рестораны'=>60,'Кофе'=>35,'Культура'=>60,'Отдых'=>75,'Магазины'=>35,_=>40};

  static int travel(LatLng from,LatLng to,RouteMode mode){
    final d=(const Distance(roundResult:false).distance(from,to)/1000.0);
    final speed=switch(mode){RouteMode.walking=>4.0,RouteMode.driving=>22.0,RouteMode.bus=>15.0};
    if(d<0.05)return 0;
    return (d*1.35/speed*60).ceil()+(mode==RouteMode.bus?12:mode==RouteMode.driving?5:0);
  }

  static GuidePlan estimate({required List<GuideOption> stops,required LatLng origin,required RouteMode mode,int startMinutes=540}){
    int time=0,spend=0;var current=origin;
    final visits=<GuideVisit>[];
    for(final p in stops){
      final t=travel(current,p.point,mode);final c=cost(p.category);
      final arrival=startMinutes+time+t;
      time+=t+visit(p.category);spend+=c;
      visits.add(GuideVisit(p,arrival,startMinutes+time,t,c));
      current=p.point;
    }
    return GuidePlan(List.unmodifiable(stops),spend,time,visits:List.unmodifiable(visits));
  }

  static GuidePlan build({required List<GuideOption> catalog,required LatLng origin,
    required Set<String> interests,required int budget,required int minutes,required RouteMode mode,
    int maxStops=8,int startMinutes=540,bool onlyNew=false,bool preferFavorites=true,
    Set<String> exclude=const {}}){
    final candidates=catalog.where((p)=>interests.contains(p.category)&&(!onlyNew||!p.visited)&&!exclude.contains(p.id)).toList();
    candidates.sort((a,b)=>a.id.compareTo(b.id));
    final selected=<GuideOption>[];final covered=<String>{};int spend=0,time=0;var current=origin;
    while(selected.length<maxStops.clamp(1,8)){
      GuideOption? best;double bestScore=-double.infinity;int bestTime=0;
      for(final p in candidates){
        final t=travel(current,p.point,mode)+visit(p.category);
        if(spend+cost(p.category)>budget||time+t>minutes)continue;
        final score=(covered.contains(p.category)?0:50)+(preferFavorites&&p.favorite?16:0)+(p.visited?0:8)-travel(current,p.point,mode)*1.3;
        if(score>bestScore){best=p;bestScore=score;bestTime=t;}
      }
      if(best==null)break;
      final chosen=best;
      selected.add(chosen);covered.add(chosen.category);spend+=cost(chosen.category);time+=bestTime;current=chosen.point;
      candidates.removeWhere((p)=>p.id==chosen.id||(p.name==chosen.name&&const Distance(roundResult:false).distance(p.point,chosen.point)<100));
    }
    return estimate(stops:selected,origin:origin,mode:mode,startMinutes:startMinutes);
  }
}
