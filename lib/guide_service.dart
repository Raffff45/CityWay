import 'package:latlong2/latlong.dart';
import 'route_service.dart';

class GuideOption {
  final String id, name, category;
  final LatLng point;
  final bool favorite, visited;
  const GuideOption(this.id,this.name,this.category,this.point,{this.favorite=false,this.visited=false});
}
class GuidePlan {
  final List<GuideOption> stops;
  final int estimatedCost, estimatedMinutes;
  const GuidePlan(this.stops,this.estimatedCost,this.estimatedMinutes);
}
class GuideService {
  // Illustrative spending allowances, not verified prices or admission fees.
  static int cost(String category)=>switch(category){'Рестораны'=>4500,'Кофе'=>2000,'Культура'=>2000,'Отдых'=>3500,'Магазины'=>3000,_=>0};
  static int visit(String category)=>switch(category){'Рестораны'=>60,'Кофе'=>35,'Культура'=>60,'Отдых'=>75,'Магазины'=>35,_=>40};
  static GuidePlan build({required List<GuideOption> catalog,required LatLng origin,required Set<String> interests,required int budget,required int minutes,required RouteMode mode}){
    final candidates=catalog.where((p)=>interests.contains(p.category)).toList();
    final selected=<GuideOption>[];final covered=<String>{};int spend=0,time=0;var current=origin;
    final speed=switch(mode){RouteMode.walking=>4.0,RouteMode.driving=>22.0,RouteMode.bus=>15.0};
    int travel(GuideOption p){final d=const Distance().as(LengthUnit.Kilometer,current,p.point);return (d*1.35/speed*60).ceil()+(mode==RouteMode.bus?12:mode==RouteMode.driving?5:0);}
    while(selected.length<8){
      GuideOption? best;double bestScore=-double.infinity;int bestTime=0;
      for(final p in candidates){
        final t=travel(p)+visit(p.category);final c=cost(p.category);
        if(spend+c>budget||time+t>minutes)continue;
        // Diverse categories, preference for new and saved places, short travel.
        final score=(covered.contains(p.category)?0:50)+(p.favorite?10:0)+(p.visited?0:8)-travel(p)*1.3;
        if(score>bestScore){best=p;bestScore=score;bestTime=t;}
      }
      if(best==null)break;
      selected.add(best);covered.add(best.category);spend+=cost(best.category);time+=bestTime;current=best.point;candidates.remove(best);
      final chosen=best;
      candidates.removeWhere((p)=>p.name==chosen.name&&const Distance().as(LengthUnit.Kilometer,p.point,chosen.point)<0.1);
    }
    return GuidePlan(selected,spend,time);
  }
}
