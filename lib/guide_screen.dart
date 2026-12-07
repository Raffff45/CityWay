import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'guide_service.dart';
import 'route_service.dart';
import 'city_effects.dart';
import 'city_fonts.dart';
import 'design_assets.dart';

// Only transferable data crosses the isolate boundary; never capture State or context.
typedef _GuideRequest=({List<GuideOption> catalog,LatLng origin,Set<String> interests,GuideConfig config,Set<String> exclude});
GuidePlan _calculateGuide(_GuideRequest request){
  final cfg=request.config;
  return GuideService.build(catalog:request.catalog,origin:request.origin,interests:request.interests,
    budget:cfg.budget,minutes:cfg.hours*60,mode:cfg.mode,maxStops:cfg.maxStops,startMinutes:cfg.startMinutes,
    onlyNew:cfg.onlyNew,preferFavorites:cfg.preferFavorites,exclude:request.exclude,pace:cfg.pace);
}

class GuideScreen extends StatefulWidget {
  final List<GuideOption> catalog;
  final LatLng origin;
  final bool hasGps;
  final Set<String> initialInterests;
  final GuideConfig initialConfig;
  final String traveler;
  const GuideScreen({super.key,required this.catalog,required this.origin,required this.hasGps,
    required this.initialInterests,this.initialConfig=const GuideConfig(),this.traveler='Путешественник'});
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
  late String pace=GuideConfig.validPace(widget.initialConfig.pace);
  late String? tripDate=widget.initialConfig.tripDate;
  GuidePlan? plan;
  bool generating=false;
  int step=0;
  int revision=0;
  final scroll=ScrollController();
  GuideConfig get config=>GuideConfig(budget:budget.round(),hours:hours,startMinutes:start,maxStops:maxStops,
    mode:mode,onlyNew:onlyNew,preferFavorites:preferFavorites,tripDate:tripDate,pace:pace);
  @override void dispose(){scroll.dispose();super.dispose();}
  String clock(int minute){
    final h=(minute~/60%24).toString().padLeft(2,'0'), m=(minute%60).toString().padLeft(2,'0');
    return '$h:$m${minute>=1440?' (+${minute~/1440} д.)':''}';
  }
  String duration(int minutes)=>minutes<60?'$minutes мин':'${minutes~/60} ч${minutes%60==0?'':' ${minutes%60} мин'}';
  String money(int value)=>'${value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(_)=>' ')} ₸';
  ColorScheme get c=>Theme.of(context).colorScheme;
  void edit(VoidCallback fn)=>setState((){fn();plan=null;revision++;});
  void message(String text)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));
  void top(){
    WidgetsBinding.instance.addPostFrameCallback((_){
      if(mounted&&scroll.hasClients)scroll.jumpTo(0);
    });
  }
  void go(int next){setState(()=>step=next);top();}
  Future<void> generate({bool alternative=false})async{
    if(generating||interests.isEmpty)return;
    final previous=plan;
    final excluded=alternative?(previous?.stops.map((p)=>p.id).toSet()??<String>{}):<String>{};
    final request=++revision;
    final input=(catalog:widget.catalog,origin:widget.origin,interests:{...interests},config:config,exclude:excluded);
    setState(()=>generating=true);
    // Let the real progress state paint before running the local planner.
    await WidgetsBinding.instance.endOfFrame;
    if(!mounted||request!=revision)return;
    try{
      final next=await compute(_calculateGuide,input);
      if(!mounted||request!=revision)return;
      if(alternative&&next.stops.isEmpty){setState(()=>generating=false);message('Другой маршрут без повторов не найден. Попробуй изменить параметры.');return;}
      setState((){plan=next;step=2;generating=false;});top();
    }catch(_){
      if(mounted&&request==revision){setState(()=>generating=false);message('Не удалось составить план. Попробуй ещё раз.');}
    }
  }
  void preset(Set<String> items,int amount,int time,String rhythm){
    edit((){interests={...items};budget=amount.toDouble();hours=time;pace=rhythm;});
    go(1);
  }
  void reorder(int index,int delta){
    final p=plan;if(p==null)return;
    final target=index+delta;if(target<0||target>=p.stops.length)return;
    final ordered=List<GuideOption>.of(p.stops);final item=ordered.removeAt(index);ordered.insert(target,item);
    final updated=GuideService.estimate(stops:ordered,origin:widget.origin,mode:mode,startMinutes:start,pace:pace);
    if(updated.estimatedMinutes>hours*60){message('Новый порядок превышает лимит времени');return;}
    setState(()=>plan=updated);
  }
  void remove(int index){
    final p=plan;if(p==null)return;
    final ordered=List<GuideOption>.of(p.stops)..removeAt(index);
    setState(()=>plan=GuideService.estimate(stops:ordered,origin:widget.origin,mode:mode,startMinutes:start,pace:pace));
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
  IconData categoryIcon(String category)=>switch(category){
    'Кофе'=>Icons.coffee_rounded,'Рестораны'=>Icons.restaurant_rounded,'Культура'=>Icons.museum_rounded,
    'Парки'=>Icons.park_rounded,'Магазины'=>Icons.shopping_bag_outlined,'Отдых'=>Icons.landscape_rounded,_=>Icons.place_outlined};
  String categoryPhoto(String category)=>switch(category){
    'Кофе'=>'coffee','Рестораны'=>'restaurant','Культура'=>'review_40','Парки'=>'picnic','Отдых'=>'kok',_=>'evening'};
  Widget image(String key,{double height=125})=>ClipRRect(borderRadius:BorderRadius.circular(18),
    child:Image.asset(localPhoto(key),height:height,width:double.infinity,fit:BoxFit.cover,
      errorBuilder:(_,__,___)=>Image.asset(localPhoto('evening'),height:height,width:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>SizedBox(height:height,child:ColoredBox(color:c.primaryContainer)))));
  Widget section(String title,Widget child){
    return Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(16),
      decoration:BoxDecoration(color:c.surface,borderRadius:BorderRadius.circular(22),border:Border.all(color:c.outlineVariant)),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:Theme.of(context).textTheme.titleMedium),const SizedBox(height:12),child]));
  }
  Widget hero(String title,String subtitle,{String eyebrow='ПЕРСОНАЛЬНЫЙ ГИД',String photo='guide_almaty'}){
    return ClipRRect(borderRadius:BorderRadius.circular(28),child:Stack(children:[
      Positioned.fill(child:Image.asset(localPhoto(photo),fit:BoxFit.cover,errorBuilder:(_,__,___)=>Image.asset(localPhoto('kok'),fit:BoxFit.cover,errorBuilder:(_,__,___)=>ColoredBox(color:c.primary)))),
      Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(
        begin:Alignment.topLeft,end:Alignment.bottomRight,
        colors:[Color.lerp(c.primary,Colors.black,.73)!.withValues(alpha:.97),Color.lerp(c.primary,Colors.black,.45)!.withValues(alpha:.82)])))),
      Padding(padding:const EdgeInsets.all(22),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[const Icon(Icons.auto_awesome_rounded,color:Color(0xffffd58b),size:18),const SizedBox(width:7),
          Expanded(child:Text(eyebrow,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:11,letterSpacing:1.4,color:Color(0xffffe4b1))))]),
        const SizedBox(height:18),Text(title,style:CityFonts.editorial(fontSize:30,color:Colors.white,height:1.16,letterSpacing:-.25)),
        const SizedBox(height:10),Text(subtitle,style:const TextStyle(color:Colors.white, height:1.5,fontSize:14)),
        const SizedBox(height:8),const Text('Тематическая иллюстрация',style:TextStyle(color:Colors.white70,fontSize:10)),
      ])),
    ]));
  }
  Widget stepper()=>Row(children:[for(var i=0;i<3;i++)Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:3),child:Column(children:[
    AnimatedContainer(duration:cityDuration(context,250),height:5,decoration:BoxDecoration(color:i<=step?c.primary:c.outlineVariant,borderRadius:BorderRadius.circular(8))),
    const SizedBox(height:6),Text(['Идея','Настройки','Маршрут'][i],style:TextStyle(color:i==step?c.primary:c.onSurfaceVariant,fontSize:11,fontWeight:i==step?FontWeight.w800:FontWeight.w500)),
  ])))]);
  Widget scenario(String name,String desc,String picture,IconData icon,VoidCallback action,int index){
    return CityStagger(index:index,child:CityPressMotion(child:Material(
      borderRadius:BorderRadius.circular(28),clipBehavior:Clip.antiAlias,
      child:Stack(children:[
        Positioned.fill(child:Image.asset(localPhoto(picture),fit:BoxFit.cover,
          errorBuilder:(_,__,___)=>ColoredBox(color:c.primary))),
        Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(
          gradient:LinearGradient(colors:[Color.lerp(c.primary,Colors.black,.78)!.withValues(alpha:.95),Colors.black.withValues(alpha:.30)],stops:const [0,1])))),
        ConstrainedBox(constraints:const BoxConstraints(minHeight:128),child:Padding(
          padding:const EdgeInsets.all(16),child:Row(children:[
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[
              Icon(icon,color:const Color(0xffffe4b1),size:20),const SizedBox(height:6),
              Text(name,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800,color:Colors.white)),
              const SizedBox(height:4),Text(desc,style:const TextStyle(fontSize:12,color:Colors.white,height:1.35)),
            ])),const SizedBox(width:12),
            const CircleAvatar(radius:18,backgroundColor:Colors.white24,foregroundColor:Colors.white,child:Icon(Icons.arrow_forward_rounded,size:18)),
          ]),
        )),
        Positioned.fill(child:Material(type:MaterialType.transparency,child:InkWell(onTap:action))),
      ]),
    )));
  }
  List<Widget> introduction()=>[
    CityReveal(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('${widget.traveler}, каким будет твоё следующее путешествие?',style:CityFonts.editorial(fontSize:30,color:c.onSurface,height:1.18)),
      const SizedBox(height:10),Text('Иногда лучший день начинается без готового плана. Расскажи, чего тебе хочется сегодня, а CityWay превратит это в твою персональную прогулку.',style:TextStyle(color:c.onSurfaceVariant,fontSize:14,height:1.5)),
    ])),
    const SizedBox(height:20),
    Text('Какое сегодня настроение?',style:Theme.of(context).textTheme.headlineSmall),
    const SizedBox(height:5),Text('Выбери сценарий или создай свой маршрут.',style:TextStyle(color:c.onSurfaceVariant)),
    const SizedBox(height:12),scenario('Романтическая прогулка','Уютные кофейни, парки и красивые виды · 4 часа · до 10 000 ₸','guide_panorama',Icons.favorite_outline,()=>preset({'Парки','Кофе','Отдых','Места'},10000,4,'relaxed'),0),
    const SizedBox(height:12),scenario('Лёгкая прогулка','Парки, культура и чашка кофе · 4 часа · до 7 000 ₸','guide_walk',Icons.park_rounded,()=>preset({'Парки','Культура','Кофе'},7000,4,'relaxed'),1),
    const SizedBox(height:12),scenario('Гастрономический день','Кофейни и рестораны · 6 часов','restaurant',Icons.restaurant_rounded,()=>preset({'Рестораны','Кофе'},20000,6,'balanced'),1),
    const SizedBox(height:12),scenario('История города','Архитектура, театры и музеи · 6 часов','review_40',Icons.museum_rounded,()=>preset({'Культура','Места','Парки'},9000,6,'balanced'),2),
    const SizedBox(height:12),scenario('День впечатлений','Развлечения и красивые места · 8 часов','guide_panorama',Icons.landscape_rounded,()=>preset({'Отдых','Парки','Кофе','Места'},18000,8,'active'),3),
    const SizedBox(height:12),scenario('Без лишних расходов','Парки и городские места · 4 часа','evening',Icons.savings_outlined,()=>preset({'Парки','Места'},0,4,'relaxed'),4),
    const SizedBox(height:12),FilledButton.icon(onPressed:()=>go(1),icon:const Icon(Icons.tune),label:const Text('Настроить свой день')),
  ];
  List<Widget> settings()=>[
    CityReveal(child:hero('Соберём твой день','Выбери интересы, темп, свободное время и бюджет. Маршрут будет построен из мест, которые есть в каталоге.',eyebrow:'НАСТРОЙКА МАРШРУТА')),
    const SizedBox(height:16),
    section('01 · Что хочется увидеть?',Wrap(spacing:8,runSpacing:5,children:[
      for(final item in guideCategories)FilterChip(avatar:Icon(categoryIcon(item),size:18),label:Text(item),selected:interests.contains(item),onSelected:generating?null:(v)=>edit((){if(v){interests.add(item);}else{interests.remove(item);}})),
    ])),
    section('02 · Ритм прогулки',Column(children:[
      for(final item in const [('relaxed','Неспешный','Больше времени на каждой остановке',Icons.spa_outlined),('balanced','Сбалансированный','Время для прогулок и открытий',Icons.explore_outlined),('active','Насыщенный','Больше мест, короче остановки',Icons.bolt_rounded)])
        Padding(padding:const EdgeInsets.only(bottom:6),child:Material(
          color:pace==item.$1?c.primaryContainer:c.surfaceContainerLow,borderRadius:BorderRadius.circular(14),
          child:ListTile(leading:Icon(item.$4,color:c.primary),title:Text(item.$2,style:const TextStyle(fontWeight:FontWeight.w700)),subtitle:Text(item.$3),
            trailing:Icon(pace==item.$1?Icons.check_circle:Icons.radio_button_unchecked,color:c.primary),
            onTap:generating?null:()=>edit(()=>pace=item.$1)))),
    ])),
    section('03 · Бюджет и время',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('До ${money(budget.round())}',style:Theme.of(context).textTheme.headlineSmall),
      Slider(value:budget,min:0,max:50000,divisions:50,onChanged:generating?null:(v)=>edit(()=>budget=v)),
      const Text('Свободное время'),
      Wrap(spacing:6,children:[for(final h in [2,3,4,5,6,7,8,9,10,11,12])ChoiceChip(label:Text('$h ч'),selected:hours==h,onSelected:generating?null:(_)=>edit(()=>hours=h))]),
      ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.calendar_today_outlined),title:const Text('Дата прогулки'),trailing:TextButton(onPressed:generating?null:pickDate,child:Text(tripDate??'Выбрать'))),
      ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.schedule),title:const Text('Начало прогулки'),trailing:TextButton(onPressed:generating?null:pickStart,child:Text(clock(start)))),
      Text('Количество мест: до $maxStops'),Slider(value:maxStops.toDouble(),min:1,max:8,divisions:7,label:'$maxStops',onChanged:generating?null:(v)=>edit(()=>maxStops=v.round())),
    ])),
    section('04 · Передвижение',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Wrap(spacing:8,children:[for(final m in RouteService.personalModes)ChoiceChip(
        avatar:Icon(m==RouteMode.driving?Icons.directions_car:Icons.directions_walk,size:18),label:Text(m==RouteMode.driving?'Авто':'Пешком'),selected:mode==m,onSelected:generating?null:(_)=>edit(()=>mode=m))]),
      const SizedBox(height:8),Text(widget.hasGps?'Старт: текущее местоположение':'Старт: условный центр Алматы (GPS не определён).',style:TextStyle(color:c.onSurfaceVariant)),
    ])),
    section('05 · Персонализация',Column(children:[
      SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Только новые места'),subtitle:const Text('Не включать уже посещённые'),value:onlyNew,onChanged:generating?null:(v)=>edit(()=>onlyNew=v)),
      SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Приоритет избранного'),subtitle:const Text('Учитывать любимые места'),value:preferFavorites,onChanged:generating?null:(v)=>edit(()=>preferFavorites=v)),
    ])),
    Text('Время и расходы приблизительные. Часы работы, реальные цены, пробки и расходы на автомобиль не проверяются.',style:TextStyle(color:c.onSurfaceVariant,fontSize:12)),
  ];
  Widget metric(IconData icon,String value,String label)=>Expanded(child:Container(
    padding:const EdgeInsets.symmetric(horizontal:6,vertical:12),
    decoration:BoxDecoration(color:c.surfaceContainerLow,borderRadius:BorderRadius.circular(16)),
    child:Column(children:[Icon(icon,color:c.primary,size:21),const SizedBox(height:5),
      FittedBox(fit:BoxFit.scaleDown,child:Text(value,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:16))),
      Text(label,style:TextStyle(color:c.onSurfaceVariant,fontSize:11))])));
  Widget stopCard(GuideVisit v,int index,int total){
    final p=v.place;
    final description=p.description.trim();
    return CityStagger(key:ValueKey(p.id),index:index,child:Container(margin:const EdgeInsets.only(bottom:12),
      child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        SizedBox(width:36,child:Column(children:[
          CircleAvatar(radius:15,backgroundColor:c.primary,foregroundColor:c.onPrimary,child:Text('${index+1}',style:const TextStyle(fontWeight:FontWeight.w800))),
          if(index<total-1)Container(height:60,width:2,margin:const EdgeInsets.only(top:5),color:c.primaryContainer),
        ])),
        const SizedBox(width:5),Expanded(child:Card(clipBehavior:Clip.antiAlias,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[Icon(Icons.schedule,color:c.primary,size:16),const SizedBox(width:5),Expanded(child:Text('${clock(v.arrival)} — ${clock(v.departure)}',style:TextStyle(color:c.primary,fontWeight:FontWeight.w800,fontSize:12)))]),
          const SizedBox(height:9),image(categoryPhoto(p.category),height:112),
          const SizedBox(height:4),Text('Тематическая иллюстрация',style:TextStyle(color:c.onSurfaceVariant,fontSize:10)),
          const SizedBox(height:7),Text(p.name,style:const TextStyle(fontWeight:FontWeight.w900,fontSize:19)),
          if(p.address.isNotEmpty)Text(p.address,style:TextStyle(color:c.onSurfaceVariant,fontSize:12)),
          const SizedBox(height:7),Wrap(spacing:7,runSpacing:5,children:[
            Chip(label:Text(p.category),avatar:Icon(categoryIcon(p.category),size:16)),
            if(!p.visited)const Chip(label:Text('Новое место')),
            if(p.favorite)const Chip(label:Text('Избранное')),
          ]),
          if(description.isNotEmpty)...[const SizedBox(height:5),Text(description,maxLines:4,overflow:TextOverflow.ellipsis)],
          const SizedBox(height:10),Container(padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:c.primaryContainer,borderRadius:BorderRadius.circular(12)),
            child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(Icons.lightbulb_outline,color:c.onPrimaryContainer,size:19),const SizedBox(width:7),
              Expanded(child:Text(GuideService.tip(p),style:TextStyle(color:c.onPrimaryContainer,fontSize:12,height:1.4)))])),
          const SizedBox(height:8),Text('${duration(v.departure-v.arrival)} на месте · ${v.cost==0?'без заложенных расходов':'~${money(v.cost)}'}',style:const TextStyle(fontWeight:FontWeight.w700,fontSize:12)),
          if(v.travelMinutes>0)Text('~${duration(v.travelMinutes)} в пути до этой точки',style:TextStyle(color:c.onSurfaceVariant,fontSize:12)),
          Wrap(spacing:0,children:[
            IconButton(tooltip:'Выше',onPressed:generating||index==0?null:()=>reorder(index,-1),icon:const Icon(Icons.arrow_upward,size:18)),
            IconButton(tooltip:'Ниже',onPressed:generating||index==total-1?null:()=>reorder(index,1),icon:const Icon(Icons.arrow_downward,size:18)),
            IconButton(tooltip:'Убрать место',onPressed:generating?null:()=>remove(index),icon:const Icon(Icons.close,size:18)),
          ]),
        ])))),
      ])));
  }
  Future<void> copyPlan(GuidePlan p)async{
    final text=[GuideService.headline(p),GuideService.introduction(p,pace),if(tripDate!=null)tripDate!,
      for(final v in p.visits)'${clock(v.arrival)} — ${clock(v.departure)} · ${v.place.name} · ~${money(v.cost)}',
      'Всего: ~${duration(p.estimatedMinutes)} · ~${money(p.estimatedCost)}',
      'План CityWay — примерная оценка. Проверь время работы и цены.'].join('\n');
    await Clipboard.setData(ClipboardData(text:text));
    if(mounted)message('План скопирован');
  }
  List<Widget> result(GuidePlan p){
    if(p.stops.isEmpty)return [
      hero('Найдём другой вариант','Не получилось подобрать места в заданных ограничениях. Попробуй увеличить время, изменить интересы или отключить фильтр новых мест.',eyebrow:'ПОДБОР МАРШРУТА'),
      const SizedBox(height:15),FilledButton(onPressed:()=>go(1),child:const Text('Изменить параметры')),
    ];
    final transit=p.visits.fold<int>(0,(sum,v)=>sum+v.travelMinutes);
    final fresh=p.stops.where((p)=>!p.visited).length;
    return [
      CityReveal(child:hero(GuideService.headline(p),GuideService.introduction(p,pace),eyebrow:'ТВОЙ ПЕРСОНАЛЬНЫЙ МАРШРУТ',photo:categoryPhoto(p.stops.first.category))),
      const SizedBox(height:14),
      Row(children:[metric(Icons.place_outlined,'${p.stops.length}','Остановок'),const SizedBox(width:8),metric(Icons.schedule,duration(p.estimatedMinutes),'Всего'),const SizedBox(width:8),metric(Icons.account_balance_wallet_outlined,'~${money(p.estimatedCost)}','Расходы')]),
      const SizedBox(height:12),
      section('Твой день в цифрах',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('${tripDate==null?'':'$tripDate · '}${clock(start)} — ${clock(start+p.estimatedMinutes)}',style:const TextStyle(fontWeight:FontWeight.w800)),
        const SizedBox(height:10),LinearProgressIndicator(value:(p.estimatedCost/(budget>0?budget:1)).clamp(0.0,1.0).toDouble(),borderRadius:BorderRadius.circular(8)),
        const SizedBox(height:6),Text('Остаток бюджета: ${money(budget.round()-p.estimatedCost)}'),
        const SizedBox(height:8),Text('В пути: ~${duration(transit)} · на остановках: ~${duration(p.estimatedMinutes-transit)}'),
        Text('Свободное время: ~${duration(hours*60-p.estimatedMinutes)} · новых мест: $fresh'),
      ])),
      Text('Программа прогулки',style:Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height:6),Text('Порядок можно менять, а лишние остановки — убирать.',style:TextStyle(color:c.onSurfaceVariant)),
      const SizedBox(height:12),
      for(var i=0;i<p.visits.length;i++)stopCard(p.visits[i],i,p.visits.length),
      section('Перед выходом',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('• Уточни расписание, цены и доступность мест.\n• Возьми воду, зарядку и удобную обувь.\n• Сохрани маршрут и отмечай посещения в CityWay.'),
        if(!widget.hasGps)const Padding(padding:EdgeInsets.only(top:6),child:Text('Начальная точка рассчитана от центра Алматы.')),
      ])),
      OutlinedButton.icon(onPressed:generating?null:()=>generate(alternative:true),icon:const Icon(Icons.refresh),label:const Text('Другой маршрут без повторов')),
      const SizedBox(height:8),OutlinedButton.icon(onPressed:generating?null:()=>copyPlan(p),icon:const Icon(Icons.copy),label:const Text('Скопировать программу')),
      const SizedBox(height:8),TextButton.icon(onPressed:generating?null:()=>go(1),icon:const Icon(Icons.tune),label:const Text('Изменить параметры')),
      Text('Это локально рассчитанный план, не проверенное расписание. Фактический маршрут можно построить после сохранения.',style:TextStyle(color:c.onSurfaceVariant,fontSize:12)),
    ];
  }
  Widget processing()=>Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),
    child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
      CityReveal(child:ClipRRect(borderRadius:BorderRadius.circular(28),child:Stack(alignment:Alignment.center,children:[
        Image.asset(localPhoto('guide_almaty'),width:double.infinity,height:220,fit:BoxFit.cover,
          errorBuilder:(_,__,___)=>SizedBox(height:220,width:double.infinity,child:ColoredBox(color:c.primaryContainer))),
        Positioned.fill(child:ColoredBox(color:Colors.black.withValues(alpha:.37))),
        RepaintBoundary(child:CustomPaint(painter:_GuideRouteSketch(c.primary),size:const Size(230,160))),
        const Positioned(left:12,bottom:10,child:Text('Схема · не реальный маршрут',style:TextStyle(color:Colors.white,fontSize:10))),
      ]))),
      const SizedBox(height:24),
      Text('Собираем твоё путешествие',textAlign:TextAlign.center,style:CityFonts.editorial(fontSize:28,color:c.onSurface,height:1.18)),
      const SizedBox(height:12),
      Text('Сравниваем варианты с учётом интересов, бюджета и времени. Результат появится после расчёта.',textAlign:TextAlign.center,style:TextStyle(color:c.onSurfaceVariant,height:1.5)),
      const SizedBox(height:20),
      const LinearProgressIndicator(),
    ])));
  @override Widget build(BuildContext context){
    final p=plan;
    return Scaffold(appBar:AppBar(title:const Text('Мой идеальный день'),
      leading:BackButton(onPressed:(){if(generating)return;if(step>0){go(step==2?1:0);}else{Navigator.pop(context);}})),
      body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),child:Column(children:[
        Padding(padding:const EdgeInsets.fromLTRB(16,8,16,8),child:stepper()),
        Expanded(child:generating?processing():ListView(controller:scroll,padding:const EdgeInsets.fromLTRB(20,8,20,20),children:[
          if(step==0)...introduction() else if(step==1)...settings() else if(p!=null)...result(p),
        ])),
        if(step==1||step==2&&p!=null&&p.stops.isNotEmpty)Material(color:c.surface,elevation:3,child:Padding(
          padding:const EdgeInsets.fromLTRB(16,10,16,10),child:SizedBox(width:double.infinity,child:FilledButton.icon(
            onPressed:generating||step==1&&interests.isEmpty?null:step==1?()=>generate():()=>Navigator.pop(context,GuideSelection(p!,mode,{...interests},config)),
            icon:Icon(step==1?Icons.auto_awesome_rounded:Icons.bookmark_add_outlined),
            label:Text(generating?'Подбираем места…':step==1?'Создать мой путеводитель':'Использовать этот путеводитель'),
          )))),
      ])))),
    );
  }
}

class _GuideRouteSketch extends CustomPainter{
  const _GuideRouteSketch(this.tint);
  final Color tint;
  @override void paint(Canvas canvas,Size size){
    final points=[Offset(size.width*.13,size.height*.77),Offset(size.width*.42,size.height*.54),Offset(size.width*.70,size.height*.66),Offset(size.width*.87,size.height*.18)];
    final path=Path()..moveTo(points.first.dx,points.first.dy);
    for(final p in points.skip(1)){path.lineTo(p.dx,p.dy);}
    canvas.drawPath(path,Paint()..color=Colors.white..strokeWidth=8..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round..style=PaintingStyle.stroke);
    canvas.drawPath(path,Paint()..color=tint..strokeWidth=4..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round..style=PaintingStyle.stroke);
    for(final p in points){
      canvas.drawCircle(p,10,Paint()..color=Colors.white);
      canvas.drawCircle(p,6,Paint()..color=tint);
    }
  }
  @override bool shouldRepaint(covariant _GuideRouteSketch oldDelegate)=>oldDelegate.tint!=tint;
}
