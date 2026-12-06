import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'route_service.dart';

/// Detailed itinerary and manual step-by-step mode. No live bus position or
/// automatic arrival detection is implied by the manual progress controls.
class JourneyScreen extends StatefulWidget {
  final RoadRoute route;
  final String destination;
  final ValueChanged<RoadRoute>? onRouteSelected;
  const JourneyScreen({super.key,required this.route,required this.destination,this.onRouteSelected});
  @override State<JourneyScreen> createState()=>_JourneyScreenState();
}
class _JourneyScreenState extends State<JourneyScreen> {
  int active=-1;
  int option=0;
  List<RoadRoute> get options=>[widget.route,...widget.route.alternatives];
  RoadRoute get selectedRoute=>options[option];
  JourneyRide? highlightedAlternative;
  final scroll=ScrollController();
  final mapController=MapController();
  List<JourneyStage> get stages=>selectedRoute.stages;
  bool get navigating=>active>=0&&active<stages.length;
  @override void dispose(){scroll.dispose();mapController.dispose();super.dispose();}
  Color stageColor(JourneyKind kind)=>switch(kind){
    JourneyKind.walk=>const Color(0xff64748b),
    JourneyKind.bus=>const Color(0xff2962d4),
    JourneyKind.trolleybus=>const Color(0xff00866a),
    JourneyKind.metro=>const Color(0xff8b4bd1),
    JourneyKind.arrival=>const Color(0xff16864b),
  };
  IconData stageIcon(JourneyKind kind)=>switch(kind){
    JourneyKind.walk=>Icons.directions_walk,
    JourneyKind.bus=>Icons.directions_bus,
    JourneyKind.trolleybus=>Icons.electric_bolt,
    JourneyKind.metro=>Icons.subway,
    JourneyKind.arrival=>Icons.flag_rounded,
  };
  String minutes(double value)=>'~${value.ceil()} мин';
  String distance(double value)=>value<1000?'~${value.round()} м':'~${(value/1000).toStringAsFixed(1)} км';
  String heading(JourneyStage s,int index){
    if(s.kind==JourneyKind.arrival)return 'Прибытие: ${s.to}';
    if(s.kind==JourneyKind.walk&&s.meters<5)return 'Вы уже у точки «${s.to}»';
    if(s.ride!=null)return 'Садитесь: ${s.ride!.title}';
    if(index>0&&stages[index-1].ride!=null&&index+1<stages.length&&stages[index+1].ride!=null){return 'Перейдите на остановку «${s.to}»';}
    if(index+1<stages.length&&stages[index+1].kind==JourneyKind.arrival){return 'Идите пешком до ${s.to}';}
    return 'Идите до остановки «${s.to}»';
  }
  void fit(List<LatLng> points){
    if(points.isEmpty)return;
    try{
      if(points.length==1||points.every((p)=>p==points.first)){mapController.move(points.first,16);}
      else{mapController.fitCamera(CameraFit.coordinates(coordinates:points,padding:const EdgeInsets.all(30),maxZoom:16));}
    }catch(_){}
  }
  void select(int index){
    setState((){active=index;highlightedAlternative=null;});
    if(index>=0&&index<stages.length){fit(stages[index].points);}
    else{fit(selectedRoute.points);}
    if(scroll.hasClients){scroll.animateTo(0,duration:const Duration(milliseconds:250),curve:Curves.easeOut);}
  }
  void focusStage(JourneyStage stage){
    setState(()=>highlightedAlternative=null);
    fit(stage.points);
  }
  void focusAlternative(JourneyRide ride){
    setState(()=>highlightedAlternative=ride);
    fit(ride.points);
  }
  void chooseOption(int index){
    setState((){option=index;active=-1;highlightedAlternative=null;});
    final chosen=selectedRoute;
    widget.onRouteSelected?.call(RoadRoute(points:chosen.points,km:chosen.km,seconds:chosen.seconds,instructions:chosen.instructions,schematic:chosen.schematic,stages:chosen.stages,alternatives:[for(var i=0;i<options.length;i++)if(i!=index)options[i]]));
    fit(chosen.points);
    if(scroll.hasClients){scroll.jumpTo(0);}
  }
  String optionLabel(RoadRoute route){
    final refs=route.stages.where((s)=>s.ride!=null).map((s)=>s.ride!.kind==JourneyKind.metro?'Метро':s.ride!.ref).join(' → ');
    return refs.isEmpty?'Пешком':refs;
  }
  Widget panel(Widget child,{Color? color}){
    final c=Theme.of(context).colorScheme;
    return Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:color??c.surface,borderRadius:BorderRadius.circular(20),border:Border.all(color:c.outlineVariant)),child:child);
  }
  Widget rideDetails(JourneyRide r,{bool recommended=false}){
    final c=Theme.of(context).colorScheme;
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),decoration:BoxDecoration(color:stageColor(r.kind),borderRadius:BorderRadius.circular(12)),
          child:Text(r.kind==JourneyKind.metro?'Метро ${r.ref}':'№ ${r.ref}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:17))),
        const SizedBox(width:10),Expanded(child:Text(recommended?'Рекомендуемый маршрут':r.title,style:const TextStyle(fontWeight:FontWeight.w700))),
      ]),
      const SizedBox(height:8),Text(r.partial?'Доступный участок до «${r.direction}»':'В сторону «${r.direction}»'),
      const SizedBox(height:5),Text('${r.stops.length-1} ${r.partial?'известных ост.':'ост.'} · ${minutes(r.minutes)} с ожиданием',style:Theme.of(context).textTheme.bodySmall),
      const SizedBox(height:6),
      ExpansionTile(
        tilePadding:EdgeInsets.zero,childrenPadding:EdgeInsets.zero,maintainState:true,
        title:Text('Все остановки (${r.stops.length})',style:TextStyle(color:c.primary,fontWeight:FontWeight.w700)),
        initiallyExpanded:recommended,
        children:[for(var i=0;i<r.stops.length;i++)
          Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
            SizedBox(width:26,height:38,child:Stack(alignment:Alignment.topCenter,children:[
              if(i<r.stops.length-1)Positioned(top:12,bottom:0,child:Container(width:2,color:stageColor(r.kind).withValues(alpha:.5))),
              Positioned(top:7,child:Container(width:i==0||i==r.stops.length-1?12:8,height:i==0||i==r.stops.length-1?12:8,decoration:BoxDecoration(color:stageColor(r.kind),shape:BoxShape.circle))),
            ])),
            Expanded(child:Padding(padding:const EdgeInsets.only(top:4,bottom:8),child:Text('${r.stops[i].name}${i==0?' · посадка':i==r.stops.length-1?' · выход':''}',style:TextStyle(fontWeight:i==0||i==r.stops.length-1?FontWeight.w800:FontWeight.w400)))),
          ]),
        ],
      ),
      Container(width:double.infinity,padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:c.primaryContainer,borderRadius:BorderRadius.circular(12)),
        child:Text('Выходите на остановке «${r.stops.last.name}»',style:TextStyle(color:c.onPrimaryContainer,fontWeight:FontWeight.w700))),
    ]);
  }
  Widget stageCard(JourneyStage s,int i){
    final c=Theme.of(context).colorScheme;
    final color=stageColor(s.kind);
    return panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        CircleAvatar(radius:20,backgroundColor:color,foregroundColor:Colors.white,child:Icon(stageIcon(s.kind),size:22)),
        const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Этап ${i+1}',style:Theme.of(context).textTheme.bodySmall),
          Text(heading(s,i),style:const TextStyle(fontSize:17,fontWeight:FontWeight.w800)),
        ])),
        IconButton(tooltip:'Показать участок на карте',onPressed:()=>focusStage(s),icon:const Icon(Icons.map_outlined)),
      ]),
      const SizedBox(height:10),
      if(s.kind==JourneyKind.walk)...[
        Text(s.meters<5?'Переход не требуется':'${minutes(s.minutes)} · ${distance(s.meters)}',style:TextStyle(color:c.primary,fontWeight:FontWeight.w800)),
        const SizedBox(height:4),Text('${s.from} → ${s.to}'),
        Text('Расстояние и время пешком ориентировочные; линия на карте схематическая.',style:Theme.of(context).textTheme.bodySmall),
      ],
      if(s.ride!=null)...[
        rideDetails(s.ride!,recommended:true),
        if(s.alternatives.isNotEmpty)...[
          const SizedBox(height:12),const Text('Также подходят',style:TextStyle(fontWeight:FontWeight.w800)),
          const SizedBox(height:4),Text('Те же остановки посадки и выхода по данным OSM. Список промежуточных остановок может отличаться.',style:Theme.of(context).textTheme.bodySmall),
          Wrap(spacing:6,runSpacing:4,children:[for(final r in s.alternatives)Chip(label:Text(r.kind==JourneyKind.metro?r.ref:'№ ${r.ref}'))]),
          for(final r in s.alternatives)ExpansionTile(tilePadding:EdgeInsets.zero,title:Text('${r.title} · ${minutes(r.minutes)}'),children:[rideDetails(r),const SizedBox(height:8),OutlinedButton.icon(onPressed:()=>focusAlternative(r),icon:const Icon(Icons.map_outlined),label:const Text('Показать вариант на карте'))]),
          Text('Общее время и цветная линия относятся к рекомендуемому маршруту.',style:Theme.of(context).textTheme.bodySmall),
        ],
      ],
      if(s.kind==JourneyKind.arrival)const Text('Здесь заканчивается этот участок. Подтвердите прибытие, когда будете на месте.'),
    ]),color:active==i?c.surfaceContainerLow:null);
  }
  Widget map(double height){
    final route=selectedRoute;
    final points=route.points;
    if(points.isEmpty)return const SizedBox.shrink();
    return SizedBox(height:height,child:ClipRRect(borderRadius:BorderRadius.circular(20),child:Stack(children:[
      FlutterMap(mapController:mapController,options:MapOptions(initialCenter:points.first,initialZoom:13,
        initialCameraFit:points.length>1&&!points.every((p)=>p==points.first)?CameraFit.coordinates(coordinates:points,padding:const EdgeInsets.all(25),maxZoom:15):null),
        children:[
          TileLayer(urlTemplate:'https://tile.openstreetmap.org/{z}/{x}/{y}.png',userAgentPackageName:'kz.cityway.cityway'),
          PolylineLayer(polylines:stages.isEmpty?[Polyline(points:points,color:Theme.of(context).colorScheme.primary,strokeWidth:5)]:[
            for(final s in stages)if(s.points.length>1)Polyline(points:s.points,color:stageColor(s.kind).withValues(alpha:highlightedAlternative==null?1:.35),strokeWidth:5),
            if(highlightedAlternative!=null)Polyline(points:highlightedAlternative!.points,color:const Color(0xffdc761d),strokeWidth:6),
          ]),
          MarkerLayer(markers:[
            Marker(point:points.first,width:26,height:26,child:const CircleAvatar(backgroundColor:Color(0xff2962d4),foregroundColor:Colors.white,child:Icon(Icons.my_location,size:15))),
            for(final s in stages)if(s.ride!=null)...[
              Marker(point:s.points.first,width:23,height:23,child:CircleAvatar(backgroundColor:stageColor(s.kind),foregroundColor:Colors.white,child:Icon(stageIcon(s.kind),size:14))),
              Marker(point:s.points.last,width:18,height:18,child:CircleAvatar(backgroundColor:stageColor(s.kind),foregroundColor:Colors.white,child:const Icon(Icons.arrow_downward,size:13))),
            ],
            Marker(point:points.last,width:32,height:32,child:const CircleAvatar(backgroundColor:Color(0xff16864b),foregroundColor:Colors.white,child:Icon(Icons.flag,size:18))),
          ]),
        ]),
      Positioned(right:8,top:8,child:Material(color:Theme.of(context).colorScheme.surface,shape:const CircleBorder(),child:IconButton(tooltip:'Весь маршрут',onPressed:(){setState(()=>highlightedAlternative=null);fit(points);},icon:const Icon(Icons.fit_screen)))),
      Positioned(bottom:4,right:4,child:Material(color:Colors.white,child:InkWell(onTap:()=>launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')),child:const Padding(padding:EdgeInsets.all(3),child:Text('© OpenStreetMap',style:TextStyle(color:Colors.black,fontSize:10)))))),
    ])));
  }
  @override Widget build(BuildContext context){
    final c=Theme.of(context).colorScheme;
    final rides=stages.where((s)=>s.ride!=null).length;
    final walkM=stages.where((s)=>s.kind==JourneyKind.walk).fold<double>(0,(sum,s)=>sum+s.meters);
    final transferCount=stages.where((s)=>s.kind==JourneyKind.arrival).length;
    final completed=stages.isNotEmpty&&active==stages.length;
    return Scaffold(appBar:AppBar(title:const Text('Поездка')),
      body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:640),child:LayoutBuilder(builder:(ctx,limits){
        final compact=limits.maxHeight<420;
        final mapHeight=(limits.maxHeight*.31).clamp(70.0,225.0).toDouble();
        return Column(children:[
          Padding(padding:const EdgeInsets.fromLTRB(16,4,16,4),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(widget.destination,maxLines:1,overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height:6),
        Text('${selectedRoute.schematic?'~':''}${(selectedRoute.seconds/60).ceil()} мин · ${selectedRoute.km.toStringAsFixed(1)} км',style:TextStyle(fontSize:25,fontWeight:FontWeight.w800,color:c.primary)),
        if(!compact&&stages.isNotEmpty)Text('Поездок: $rides · пешком ${distance(walkM)} · пунктов назначения: $transferCount'),
        const SizedBox(height:8),map(mapHeight),
        if(highlightedAlternative!=null)Text('Оранжевый: ${highlightedAlternative!.title} · вариант участка',maxLines:1,overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.bodySmall),
          ])),
          Expanded(child:ListView(controller:scroll,padding:const EdgeInsets.fromLTRB(16,4,16,16),children:[
        if(options.length>1&&!navigating&&!completed)...[
          const SizedBox(height:8),Text('Варианты поездки',style:Theme.of(context).textTheme.titleMedium),
          const SizedBox(height:6),
          for(var i=0;i<options.length;i++)Padding(padding:const EdgeInsets.only(bottom:6),child:ListTile(
            shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14),side:BorderSide(color:option==i?c.primary:c.outlineVariant)),
            selected:option==i,
            leading:Icon(option==i?Icons.check_circle:Icons.radio_button_unchecked),
            title:Text(optionLabel(options[i])),
            subtitle:Text(i==option?'Выбранный вариант':'Другой вариант'),
            trailing:Text('~${(options[i].seconds/60).ceil()} мин · ${options[i].km.toStringAsFixed(1)} км'),
            onTap:()=>chooseOption(i),
          )),
        ],
        if(selectedRoute.schematic)Text('Схема по остановкам. Время, ожидание и расстояния приблизительные. Нет данных о движении транспорта в реальном времени. На восстановленных участках возможны пропущенные остановки; сторона посадки не подтверждена.',style:Theme.of(context).textTheme.bodySmall),
        if(completed)...[
          const SizedBox(height:16),panel(const Column(children:[Icon(Icons.check_circle_outline,size:44,color:Color(0xff16864b)),Text('Поездка завершена',style:TextStyle(fontWeight:FontWeight.w800,fontSize:22)),Text('Вы вручную отметили все этапы выполненными.')])),
        ]else if(navigating)...[
          const SizedBox(height:14),Text('Текущий этап ${active+1} из ${stages.length}',style:Theme.of(context).textTheme.titleMedium),
          const SizedBox(height:6),LinearProgressIndicator(value:(active+1)/stages.length),const SizedBox(height:10),
          KeyedSubtree(key:ValueKey('active-$option-$active'),child:stageCard(stages[active],active)),
          const SizedBox(height:10),TextButton(onPressed:()=>select(-1),child:const Text('Показать все этапы')),
        ]else...[
          const SizedBox(height:14),Text('Маршрут по этапам',style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:10),
          for(var i=0;i<stages.length;i++)...[
            KeyedSubtree(key:ValueKey('overview-$option-$i'),child:stageCard(stages[i],i)),
            if(i<stages.length-1)const SizedBox(height:10,child:Center(child:VerticalDivider(width:12,thickness:2))),
          ],
          if(stages.isEmpty)...[
            for(final instruction in selectedRoute.instructions)ListTile(leading:const Icon(Icons.directions),title:Text(instruction)),
            if(selectedRoute.instructions.isEmpty)const Text('Маршрут показан на карте. Пошаговые указания для этого режима пока недоступны.'),
          ],
        ],
        const SizedBox(height:16),
      ])),
        ]);
      }))),
      bottomNavigationBar:stages.isEmpty?null:SafeArea(child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[
        if(navigating&&active>0)...[IconButton(tooltip:'Предыдущий этап',onPressed:()=>select(active-1),icon:const Icon(Icons.arrow_back)),const SizedBox(width:8)],
        Expanded(child:FilledButton.icon(
          onPressed:(){if(completed){Navigator.pop(context);}else{select(active+1);}},
          icon:Icon(completed?Icons.check:navigating?Icons.arrow_forward:Icons.navigation_outlined),
          label:Text(completed?'Закрыть поездку':!navigating?'Начать по этапам':stages[active].kind==JourneyKind.arrival?'Подтвердить прибытие':'Следующий этап'),
        )),
      ]))),
    );
  }
}
