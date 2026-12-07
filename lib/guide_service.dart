import 'package:latlong2/latlong.dart';
import 'route_service.dart';

const guideCategories = ['Рестораны','Кофе','Культура','Парки','Магазины','Отдых','Места'];

class GuideOption {
  final String id, name, category;
  final LatLng point;
  final bool favorite, visited, landmark;
  final String description,address;
  const GuideOption(this.id,this.name,this.category,this.point,{this.favorite=false,this.visited=false,this.landmark=false,this.description='',this.address=''});
}

class GuideConfig {
  final int budget, hours, startMinutes, maxStops;
  final RouteMode mode;
  final bool onlyNew, preferFavorites;
  final String? tripDate;
  final String pace;
  static String validPace(Object? value)=>const ['relaxed','balanced','active'].contains(value)?value as String:'balanced';
  static String? validDate(Object? input){
    if(input is! String||!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(input))return null;
    final date=DateTime.tryParse(input);
    return date!=null&&date.toIso8601String().split('T').first==input?input:null;
  }
  const GuideConfig({this.budget=15000,this.hours=6,this.startMinutes=540,this.maxStops=5,
    this.mode=RouteMode.walking,this.onlyNew=false,this.preferFavorites=true,this.tripDate,this.pace='balanced'});
  factory GuideConfig.fromJson(Map<String,dynamic> data) {
    int number(String key,int fallback,int min,int max) {
      final value=data[key];
      return value is num?value.toInt().clamp(min,max).toInt():fallback;
    }
    final h=number('hours',6,2,12);
    return GuideConfig(
      budget:number('budget',15000,0,50000),hours:h,startMinutes:number('startMinutes',540,0,1439),
      maxStops:number('maxStops',5,1,8),
      mode:RouteService.personalMode(data['mode']),
      onlyNew:data['onlyNew']==true,preferFavorites:data['preferFavorites']!=false,tripDate:validDate(data['tripDate']),pace:validPace(data['pace']),
    );
  }
  Map<String,dynamic> toJson()=>{'budget':budget,'hours':hours,'startMinutes':startMinutes,
    'maxStops':maxStops,'mode':RouteService.personalMode(mode.name).name,'onlyNew':onlyNew,'preferFavorites':preferFavorites,'tripDate':tripDate,'pace':validPace(pace)};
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

  static int stay(String category,String pace){
    final base=visit(category);
    return switch(pace){'relaxed'=>(base*1.25/5).ceil()*5,'active'=>(base*.8/5).ceil()*5,_=>base};
  }

  static double timingBonus(String category,int arrival){
    final h=(arrival%1440)/60;
    if(category=='Рестораны')return (h>=12&&h<15)||(h>=18&&h<21)?12:-7;
    if(category=='Кофе')return h>=8&&h<12?10:h>=15&&h<18?6:0;
    if(category=='Парки')return h>=8&&h<19?5:-5;
    return 0;
  }

  static int travel(LatLng from,LatLng to,RouteMode mode){
    final d=(const Distance(roundResult:false).distance(from,to)/1000.0);
    final speed=switch(mode){RouteMode.walking=>4.0,RouteMode.driving=>22.0,RouteMode.bus=>15.0};
    if(d<0.05)return 0;
    return (d*1.35/speed*60).ceil()+(mode==RouteMode.bus?12:mode==RouteMode.driving?5:0);
  }

  static GuidePlan estimate({required List<GuideOption> stops,required LatLng origin,required RouteMode mode,int startMinutes=540,String pace='balanced'}){
    int time=0,spend=0;var current=origin;
    final visits=<GuideVisit>[];
    for(final p in stops){
      final t=travel(current,p.point,mode);final c=cost(p.category);
      final arrival=startMinutes+time+t;
      time+=t+stay(p.category,pace);spend+=c;
      visits.add(GuideVisit(p,arrival,startMinutes+time,t,c));
      current=p.point;
    }
    return GuidePlan(List.unmodifiable(stops),spend,time,visits:List.unmodifiable(visits));
  }

  static GuidePlan build({required List<GuideOption> catalog,required LatLng origin,
    required Set<String> interests,required int budget,required int minutes,required RouteMode mode,
    int maxStops=8,int startMinutes=540,bool onlyNew=false,bool preferFavorites=true,
    Set<String> exclude=const {},String pace='balanced'}){
    // Shortlist per category keeps large local catalogs responsive. Keep nearby,
    // favorite and known landmarks; compare three different route strategies.
    final buckets=<String,List<({GuideOption place,double rank})>>{};
    for(final p in catalog){
      if(!interests.contains(p.category)||onlyNew&&p.visited||exclude.contains(p.id)||cost(p.category)>budget)continue;
      final t=travel(origin,p.point,mode);
      if(t+stay(p.category,pace)>minutes)continue;
      final rank=t.toDouble()-(preferFavorites&&p.favorite?18:0)-(p.landmark?10:0)-(p.visited?0:3);
      (buckets[p.category]??=[]).add((place:p,rank:rank));
    }
    final candidates=<GuideOption>[];
    for(final bucket in buckets.values){
      bucket.sort((a,b){final d=a.rank.compareTo(b.rank);return d!=0?d:a.place.id.compareTo(b.place.id);});
      candidates.addAll(bucket.take(24).map((x)=>x.place));
    }
    candidates.sort((a,b)=>a.id.compareTo(b.id));
    final limit=maxStops.clamp(1,8).toInt();
    GuidePlan? bestPlan;
    double bestQuality=-double.infinity;
    for(final strategy in [0,1,2]){
      final pool=List<GuideOption>.of(candidates);
      final selected=<GuideOption>[];
      final counts=<String,int>{};
      var spend=0,time=0;
      var current=origin;
      while(selected.length<limit){
        GuideOption? best;
        double bestScore=-double.infinity;
        int bestTime=0;
        for(final p in pool){
          final transit=travel(current,p.point,mode);
          final t=transit+stay(p.category,pace);
          if(spend+cost(p.category)>budget||time+t>minutes)continue;
          final repeats=counts[p.category]??0;
          final diversity=repeats==0?(strategy==1?35:48):-repeats*10;
          final score=diversity+(preferFavorites&&p.favorite?16:0)+(p.visited?0:8)
            +(p.landmark?(strategy==2?20:9):0)
            +timingBonus(p.category,startMinutes+time+transit)
            -transit*(strategy==1?2.0:strategy==2 ? .85 : 1.25)
            -cost(p.category)/(strategy==1?700:1800);
          if(score>bestScore){best=p;bestScore=score;bestTime=t;}
        }
        if(best==null)break;
        final chosen=best;
        selected.add(chosen);
        counts.update(chosen.category,(v)=>v+1,ifAbsent:()=>1);
        spend+=cost(chosen.category);time+=bestTime;current=chosen.point;
        pool.removeWhere((p)=>p.id==chosen.id||(p.name.trim().toLowerCase()==chosen.name.trim().toLowerCase()&&const Distance(roundResult:false).distance(p.point,chosen.point)<100));
      }
      final plan=estimate(stops:selected,origin:origin,mode:mode,startMinutes:startMinutes,pace:pace);
      final transit=plan.visits.fold<int>(0,(sum,v)=>sum+v.travelMinutes);
      final quality=selected.length*24+counts.length*22
        +selected.where((p)=>!p.visited).length*5
        +selected.where((p)=>p.landmark).length*8
        +(preferFavorites?selected.where((p)=>p.favorite).length*8:0)
        +plan.visits.fold<double>(0,(sum,v)=>sum+timingBonus(v.place.category,v.arrival))
        -transit*(pace=='relaxed'?1.5:1.0)-plan.estimatedCost/2500;
      if(quality>bestQuality){bestQuality=quality;bestPlan=plan;}
    }
    return bestPlan??estimate(stops:[],origin:origin,mode:mode,startMinutes:startMinutes,pace:pace);
  }

  static String headline(GuidePlan plan){
    final kinds=plan.stops.map((p)=>p.category).toSet();
    if(kinds.isEmpty)return 'Новый маршрут';
    if(kinds.every((c)=>c=='Кофе'||c=='Рестораны'))return 'Алматы со вкусом';
    if(kinds.contains('Культура')&&kinds.contains('Парки'))return 'Между историей и зеленью';
    if(kinds.contains('Культура'))return 'Город историй и искусства';
    if(kinds.contains('Парки'))return 'Город в спокойном ритме';
    if(kinds.contains('Отдых'))return 'День маленьких приключений';
    return 'Алматы с новой стороны';
  }
  static String introduction(GuidePlan plan,String pace){
    if(plan.stops.isEmpty)return 'Подберём другой набор мест, если изменить параметры.';
    final first=plan.stops.first.name;
    final last=plan.stops.last.name;
    final fresh=plan.stops.where((p)=>!p.visited).length;
    final rhythm=switch(pace){'relaxed'=>'Без спешки, с запасом времени на впечатления.', 'active'=>'Насыщенный день с короткими остановками.',_=>'Сбалансированный ритм прогулки.'};
    return 'Начни с места «$first»${plan.stops.length>1?', а заверши маршрут в «$last»':''}. $rhythm Новых для тебя мест: $fresh из ${plan.stops.length}.';
  }
  static String tip(GuideOption p)=>switch(p.category){
    'Кофе'=>'Сделай паузу, выбери напиток и отдохни перед следующей остановкой.',
    'Рестораны'=>'Оставь время на обед или ужин. Проверь меню и наличие мест.',
    'Культура'=>'Обрати внимание на архитектуру и экспозицию; проверь расписание и билеты.',
    'Парки'=>'Пройдись по аллеям, отдохни и сделай несколько кадров.',
    'Магазины'=>'Посмотри ассортимент; покупки не обязательны.',
    'Отдых'=>'Выдели время на впечатления и фотографии. Уточни условия посещения.',
    _=>'Рассмотри детали места и сохрани впечатление в фотодневнике.',
  };
}
