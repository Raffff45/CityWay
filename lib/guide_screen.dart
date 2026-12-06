import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'guide_service.dart';
import 'route_service.dart';
class GuideScreen extends StatefulWidget {
  final List<GuideOption> catalog;
  final LatLng origin;
  final bool hasGps;
  final Set<String> initialInterests;
  const GuideScreen({super.key,required this.catalog,required this.origin,required this.hasGps,required this.initialInterests});
  @override State<GuideScreen> createState()=>_GuideScreenState();
}
class GuideSelection {
  final GuidePlan plan;final RouteMode mode;final Set<String> interests;
  const GuideSelection(this.plan,this.mode,this.interests);
}
class _GuideScreenState extends State<GuideScreen>{
  late Set<String> interests=widget.initialInterests.isEmpty?{'Парки','Культура','Кофе'}:{...widget.initialInterests};
  double budget=15000;int hours=6;RouteMode mode=RouteMode.walking;GuidePlan? plan;
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Мой идеальный день')),body:ListView(padding:const EdgeInsets.all(20),children:[
    Text('Персональный путеводитель',style:Theme.of(context).textTheme.headlineMedium),const SizedBox(height:8),Text(widget.hasGps?'Старт: ваше местоположение':'Старт для оценки: центр Алматы. Для фактического маршрута понадобится GPS.'),const SizedBox(height:20),const Text('Интересы'),Wrap(spacing:8,children:[for(final item in ['Рестораны','Кофе','Культура','Парки','Магазины','Отдых','Места'])FilterChip(label:Text(item),selected:interests.contains(item),onSelected:(v)=>setState((){if(v){interests.add(item);}else{interests.remove(item);}plan=null;}))]),const SizedBox(height:18),Text('Бюджет на посещения: ${budget.round()} ₸'),Slider(value:budget,min:0,max:50000,divisions:50,label:'${budget.round()} ₸',onChanged:(v)=>setState((){budget=v;plan=null;})),const Text('Свободное время'),Wrap(spacing:8,children:[for(final h in [2,4,6,8,12])ChoiceChip(label:Text('$h ч'),selected:hours==h,onSelected:(_)=>setState((){hours=h;plan=null;}))]),const SizedBox(height:18),const Text('Передвижение'),Wrap(spacing:8,children:[for(final m in RouteMode.values)ChoiceChip(label:Text(switch(m){RouteMode.walking=>'Пешком',RouteMode.driving=>'Авто',RouteMode.bus=>'Автобус'}),selected:mode==m,onSelected:(_)=>setState((){mode=m;plan=null;}))]),const SizedBox(height:18),FilledButton.icon(onPressed:interests.isEmpty?null:()=>setState(()=>plan=GuideService.build(catalog:widget.catalog,origin:widget.origin,interests:interests,budget:budget.round(),minutes:hours*60,mode:mode)),icon:const Icon(Icons.auto_awesome),label:const Text('Подобрать места')),const SizedBox(height:12),const Text('Стоимость и длительность посещений — условные оценки по категориям, без стоимости проезда, проверенного расписания и времени работы. Фактический маршрут рассчитывается отдельно.'),
    if(plan!=null)...[const SizedBox(height:20),if(plan!.stops.isEmpty)const Text('Нет подходящих мест. Измените бюджет, интересы или время.')else...[Text('${plan!.stops.length} мест · около ${plan!.estimatedMinutes} мин · ${plan!.estimatedCost} ₸',style:Theme.of(context).textTheme.titleLarge),for(var i=0;i<plan!.stops.length;i++)ListTile(contentPadding:EdgeInsets.zero,leading:CircleAvatar(child:Text('${i+1}')),title:Text(plan!.stops[i].name),subtitle:Text('${plan!.stops[i].category} · ~${GuideService.visit(plan!.stops[i].category)} мин · ~${GuideService.cost(plan!.stops[i].category)} ₸')),FilledButton(onPressed:()=>Navigator.pop(context,GuideSelection(plan!,mode,interests)),child:const Text('Использовать этот путеводитель'))]],
  ]));
}
