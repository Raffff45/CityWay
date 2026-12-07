import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'guide_service.dart';
import 'route_service.dart';

class GuideScreen extends StatefulWidget {
  final List<GuideOption> catalog;
  final LatLng origin;
  final bool hasGps;
  final Set<String> initialInterests;
  final GuideConfig initialConfig;
  const GuideScreen({super.key,required this.catalog,required this.origin,required this.hasGps,
    required this.initialInterests,this.initialConfig=const GuideConfig()});
  @override State<GuideScreen> createState()=>_GuideScreenState();
}
class GuideSelection {
  final GuidePlan plan;
  final RouteMode mode;
  final Set<String> interests;
  final GuideConfig config;
  const GuideSelection(this.plan,this.mode,this.interests,this.config);
}
class _GuideScreenState extends State<GuideScreen>{
  late Set<String> interests=widget.initialInterests.isEmpty?{'Парки','Культура','Кофе'}:{...widget.initialInterests};
  late double budget=widget.initialConfig.budget.toDouble();
  late int hours=widget.initialConfig.hours, start=widget.initialConfig.startMinutes, maxStops=widget.initialConfig.maxStops;
  late RouteMode mode=RouteService.personalMode(widget.initialConfig.mode.name);
  late bool onlyNew=widget.initialConfig.onlyNew,preferFavorites=widget.initialConfig.preferFavorites;
  late String? tripDate=widget.initialConfig.tripDate;
  GuidePlan? plan;
  GuideConfig get config=>GuideConfig(budget:budget.round(),hours:hours,startMinutes:start,maxStops:maxStops,
    mode:mode,onlyNew:onlyNew,preferFavorites:preferFavorites,tripDate:tripDate);
  String clock(int minute){
    final h=(minute~/60%24).toString().padLeft(2,'0'), m=(minute%60).toString().padLeft(2,'0');
    return '$h:$m${minute>=1440?' (+${minute~/1440} д.)':''}';
  }
  void edit(VoidCallback fn)=>setState((){fn();plan=null;});
  void message(String text)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));
  void generate({bool alternative=false}){
    final next=GuideService.build(catalog:widget.catalog,origin:widget.origin,interests:interests,
      budget:budget.round(),minutes:hours*60,mode:mode,maxStops:maxStops,startMinutes:start,
      onlyNew:onlyNew,preferFavorites:preferFavorites,
      exclude:alternative?(plan?.stops.map((p)=>p.id).toSet()??<String>{}):<String>{});
    if(alternative&&next.stops.isEmpty){message('Не нашлось другого плана без повторов. Измените параметры.');return;}
    setState(()=>plan=next);
  }
  void preset(Set<String> items,int money,int duration)=>edit((){interests={...items};budget=money.toDouble();hours=duration;});
  void reorder(int index,int delta){
    final p=plan;if(p==null)return;
    final target=index+delta;if(target<0||target>=p.stops.length)return;
    final ordered=List<GuideOption>.of(p.stops);final item=ordered.removeAt(index);ordered.insert(target,item);
    final updated=GuideService.estimate(stops:ordered,origin:widget.origin,mode:mode,startMinutes:start);
    if(updated.estimatedMinutes>hours*60){message('Новый порядок превышает лимит времени');return;}
    setState(()=>plan=updated);
  }
  void remove(int index){
    final p=plan;if(p==null)return;
    final ordered=List<GuideOption>.of(p.stops)..removeAt(index);
    setState(()=>plan=GuideService.estimate(stops:ordered,origin:widget.origin,mode:mode,startMinutes:start));
  }
  Future<void> pickDate()async{
    final now=DateTime.now();final today=DateTime(now.year,now.month,now.day);
    final last=DateTime(today.year+5,today.month,today.day);
    final saved=DateTime.tryParse(tripDate??'');
    final date=await showDatePicker(context:context,initialDate:saved!=null&&!saved.isBefore(today)&&!saved.isAfter(last)?saved:today,firstDate:today,lastDate:last);
    if(date!=null&&mounted)edit(()=>tripDate=date.toIso8601String().split('T').first);
  }
  Future<void> pickStart() async{
    final t=await showTimePicker(context:context,initialTime:TimeOfDay(hour:start~/60,minute:start%60));
    if(t!=null&&mounted)edit(()=>start=t.hour*60+t.minute);
  }
  Widget section(String title,Widget child){
    final c=Theme.of(context).colorScheme;
    return Padding(padding:const EdgeInsets.only(bottom:12),child:Container(
      padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:c.surface,borderRadius:BorderRadius.circular(20),border:Border.all(color:c.outlineVariant)),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:Theme.of(context).textTheme.titleMedium),const SizedBox(height:10),child]),
    ));
  }
  @override Widget build(BuildContext context){
    final c=Theme.of(context).colorScheme;final p=plan;
    return Scaffold(appBar:AppBar(title:const Text('Мой идеальный день')),
      body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),child:ListView(padding:const EdgeInsets.all(16),children:[
        Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:c.primaryContainer,borderRadius:BorderRadius.circular(24)),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Icon(Icons.auto_awesome,color:c.onPrimaryContainer,size:30),const SizedBox(height:8),
            Text('Твой город, твой маршрут',style:TextStyle(fontSize:25,fontWeight:FontWeight.w800,color:c.onPrimaryContainer)),
            const SizedBox(height:6),Text(widget.hasGps?'Старт: текущее местоположение':'Оценка от центра Алматы. Для расчёта фактического маршрута понадобится GPS.',style:TextStyle(color:c.onPrimaryContainer)),
          ])),
        const SizedBox(height:16),
        section('Готовые сценарии',Wrap(spacing:8,runSpacing:6,children:[
          ActionChip(label:const Text('Прогулка'),onPressed:()=>preset({'Парки','Культура','Кофе'},7000,4)),
          ActionChip(label:const Text('Гастротур'),onPressed:()=>preset({'Рестораны','Кофе'},20000,6)),
          ActionChip(label:const Text('Экономный день'),onPressed:()=>preset({'Парки','Места'},0,4)),
        ])),
        section('Что интересно?',Wrap(spacing:8,runSpacing:5,children:[
          for(final item in guideCategories)FilterChip(label:Text(item),selected:interests.contains(item),onSelected:(v)=>edit((){if(v){interests.add(item);}else{interests.remove(item);}})),
        ])),
        section('Бюджет и время',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('До ${budget.round()} ₸',style:Theme.of(context).textTheme.headlineSmall),
          Slider(value:budget,min:0,max:50000,divisions:50,onChanged:(v)=>edit(()=>budget=v)),
          const Text('Свободное время'),
          Wrap(spacing:6,children:[for(final h in [2,4,6,8,10,12])ChoiceChip(label:Text('$h ч'),selected:hours==h,onSelected:(_)=>edit(()=>hours=h))]),
          ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.calendar_today_outlined),title:const Text('Дата прогулки'),trailing:TextButton(onPressed:pickDate,child:Text(tripDate??'Выбрать'))),
          ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.schedule),title:const Text('Начало прогулки'),trailing:TextButton(onPressed:pickStart,child:Text(clock(start)))),
          Text('Количество мест: до $maxStops'),Slider(value:maxStops.toDouble(),min:1,max:8,divisions:7,label:'$maxStops',onChanged:(v)=>edit(()=>maxStops=v.round())),
        ])),
        section('Передвижение',Wrap(spacing:8,children:[
          for(final m in RouteService.personalModes)ChoiceChip(avatar:Icon(switch(m){RouteMode.walking=>Icons.directions_walk,RouteMode.driving=>Icons.directions_car,RouteMode.bus=>Icons.directions_walk},size:18),label:Text(switch(m){RouteMode.walking=>'Пешком',RouteMode.driving=>'Авто',RouteMode.bus=>'Пешком'}),selected:mode==m,onSelected:(_)=>edit(()=>mode=m)),
        ])),
        section('Предпочтения',Column(children:[
          SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Только новые места'),value:onlyNew,onChanged:(v)=>edit(()=>onlyNew=v)),
          SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Приоритет избранного'),value:preferFavorites,onChanged:(v)=>edit(()=>preferFavorites=v)),
        ])),
        FilledButton.icon(onPressed:interests.isEmpty?null:()=>generate(),icon:const Icon(Icons.auto_awesome),label:const Text('Составить путеводитель')),
        const SizedBox(height:10),const Text('Расходы и время приблизительные. Цены, часы работы, пробки и расходы на автомобиль не учитываются.'),
        if(p!=null)...[
          const SizedBox(height:20),
          if(p.stops.isEmpty)section('Нет подходящих мест',const Text('Измените интересы, бюджет или время.'))
          else...[
            section('Ваш план',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text('${p.stops.length} мест · ~${p.estimatedMinutes} мин · ~${p.estimatedCost} ₸',style:Theme.of(context).textTheme.titleLarge),
              const SizedBox(height:8),Text('${tripDate==null?'':'$tripDate · '}${clock(start)} — ${clock(start+p.estimatedMinutes)}'),
              const SizedBox(height:12),
              for(int i=0;i<p.visits.length;i++)...[
                if(p.visits[i].travelMinutes>0)Padding(padding:const EdgeInsets.only(bottom:4),child:Text('~${p.visits[i].travelMinutes} мин в пути',style:Theme.of(context).textTheme.bodySmall)),
                Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  CircleAvatar(radius:15,child:Text('${i+1}')),const SizedBox(width:10),
                  Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                    Text('${clock(p.visits[i].arrival)} — ${clock(p.visits[i].departure)}',style:TextStyle(color:c.primary,fontWeight:FontWeight.w700,fontSize:12)),
                    Text(p.visits[i].place.name,style:const TextStyle(fontWeight:FontWeight.w700)),
                    Text('${p.visits[i].place.category} · ~${p.visits[i].cost} ₸',style:Theme.of(context).textTheme.bodySmall),
                    Wrap(spacing:0,children:[
                      IconButton(tooltip:'Выше',onPressed:i==0?null:()=>reorder(i,-1),icon:const Icon(Icons.arrow_upward,size:18)),
                      IconButton(tooltip:'Ниже',onPressed:i==p.visits.length-1?null:()=>reorder(i,1),icon:const Icon(Icons.arrow_downward,size:18)),
                      IconButton(tooltip:'Убрать место',onPressed:()=>remove(i),icon:const Icon(Icons.close,size:18)),
                    ]),
                  ])),
                ]),if(i<p.visits.length-1)const Divider(),
              ],
            ])),
            OutlinedButton.icon(onPressed:()=>generate(alternative:true),icon:const Icon(Icons.refresh),label:const Text('Другой вариант')),
            const SizedBox(height:8),
            FilledButton(onPressed:()=>Navigator.pop(context,GuideSelection(p,mode,{...interests},config)),child:const Text('Использовать этот путеводитель')),
          ],
        ],
      ]))),
    );
  }
}
