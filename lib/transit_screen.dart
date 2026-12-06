import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'transit_service.dart';
import 'aet_catalog.dart';

IconData transitIcon(TransitKind kind)=>switch(kind){TransitKind.bus=>Icons.directions_bus,TransitKind.trolleybus=>Icons.electric_bolt,TransitKind.metro=>Icons.subway};
class TransitScreen extends StatefulWidget {
  final LatLng? origin;
  const TransitScreen({super.key,this.origin});
  @override State<TransitScreen> createState()=>_TransitScreenState();
}
class _TransitScreenState extends State<TransitScreen>{
  late Future<List<BusLine>> data=TransitService.load();
  late LatLng? gps=widget.origin;
  String query='';TransitKind? kind;bool nearby=false,locating=false;
  double distance(BusLine line)=>line.stops.map((s)=>TransitService.km(gps!,s.point)).reduce((a,b)=>a<b?a:b);
  Future<void> locate()async{
    if(locating)return;
    setState(()=>locating=true);
    try{
      if(!await Geolocator.isLocationServiceEnabled())throw Exception('Включите GPS');
      var p=await Geolocator.checkPermission();if(p==LocationPermission.denied)p=await Geolocator.requestPermission();
      if(p==LocationPermission.denied||p==LocationPermission.deniedForever)throw Exception('Нет разрешения на геолокацию');
      final pos=await Geolocator.getCurrentPosition(locationSettings:const LocationSettings(timeLimit:Duration(seconds:15)));
      if(mounted)setState((){gps=LatLng(pos.latitude,pos.longitude);nearby=true;});
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Геолокация недоступна: $e')));}
    finally{if(mounted)setState(()=>locating=false);}
  }
  void _refresh(){
    final pending=TransitService.load(refresh:true);
    setState((){data=pending;});
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Транспорт Алматы'),actions:[IconButton(tooltip:'Обновить данные',onPressed:_refresh,icon:const Icon(Icons.refresh))]),
    body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:640),child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(12,8,12,4),child:TextField(onChanged:(v)=>setState(()=>query=v.trim().toLowerCase()),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Номер маршрута или остановка'))),
      SingleChildScrollView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:12),child:Row(children:[
        ChoiceChip(label:const Text('Все'),selected:kind==null,onSelected:(_)=>setState(()=>kind=null)),
        for(final k in TransitKind.values)...[const SizedBox(width:6),ChoiceChip(avatar:Icon(transitIcon(k),size:18),label:Text(k.label),selected:kind==k,onSelected:(_)=>setState(()=>kind=k))],
      ])),
      Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:Row(children:[
        FilterChip(avatar:const Icon(Icons.near_me_outlined,size:18),label:Text(locating?'GPS…':'Рядом · до 800 м'),selected:nearby,onSelected:(v){if(v&&gps==null){locate();}else{setState(()=>nearby=v);}}),
        const Spacer(),TextButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const _MetroStations())),icon:const Icon(Icons.subway),label:const Text('Станции метро')),
      ])),
      Expanded(child:FutureBuilder<List<BusLine>>(future:data,builder:(ctx,snapshot){
        final all=snapshot.data??[];
        if(all.isEmpty&&snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
        if(all.isEmpty&&snapshot.hasError)return Center(child:Padding(padding:const EdgeInsets.all(20),child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('Не удалось загрузить маршруты. Проверьте интернет.'),TextButton(onPressed:_refresh,child:const Text('Повторить'))])));
        final counts=TransitService.routeCounts(all);
        final names=TransitService.stopNameCoverage(all);
        final numeric=RegExp(r'^\d+$').hasMatch(query);
        final list=all.where((l)=>(kind==null||l.kind==kind)&&(!nearby||gps!=null&&distance(l)<=.8)&&(numeric?l.ref.toLowerCase()==query:'${l.ref} ${l.name} ${l.stops.map((s)=>s.name).join(' ')}'.toLowerCase().contains(query))).toList();
        if(nearby&&gps!=null)list.sort((a,b)=>distance(a).compareTo(distance(b)));
        return ListView.builder(itemCount:list.length+1,itemBuilder:(ctx,i){
          if(i==0){return Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('${counts[TransitKind.bus]??0} автобусных маршрутов',style:Theme.of(context).textTheme.titleLarge),
            const SizedBox(height:5),
            Text('Троллейбусы: ${counts[TransitKind.trolleybus]??0} · Метро: ${counts[TransitKind.metro]??0}'),
            Text('В базе: ${all.length} участков и направлений · Найдено: ${list.length}'),
            if(all.any((l)=>l.partial))Text('Неполных участков: ${all.where((l)=>l.partial).length}. Короткие пропуски по списку перевозчика показаны схематически.'),
            if(names.total>0)Text('Названия указаны у ${names.total-names.unnamed} из ${names.total} записей остановок (с учётом повторов).'),
            if(names.unnamed>0)const Text('Остановки без названия сохранены на карте по координатам.'),
            if(AetCatalog.notice!=null)Text(AetCatalog.notice!),
            if(TransitService.aetRoutes>0)...[
              Text('Алматыэлектротранс: ${TransitService.aetRoutes} маршрутов · сопоставлено названий: ${TransitService.aetNames}'),
              Text('Дополнительные участки по порядку перевозчика: ${TransitService.aetSegments} · номеров: ${TransitService.aetRoutableRoutes}'),
              const Text('Сопоставленные остановки: координаты приблизительные, сторона посадки не подтверждена.'),
              TextButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const _AetDirectory())),icon:const Icon(Icons.list_alt),label:const Text('Списки остановок перевозчика')),
            ],
            if(TransitService.updatedAt!=null)Text('Обновлено: ${TransitService.updatedAt!.toLocal().toIso8601String().split('T').first}'),
            if(TransitService.stopIndexNotice!=null)Text(TransitService.stopIndexNotice!),
            if(TransitService.loadNotice!=null)Text(TransitService.loadNotice!),
            TextButton.icon(onPressed:()=>launchUrl(Uri.parse('https://www.gov.kz/org/almaty-upt/activities/11208?lang=ru&parentId=11207')),icon:const Icon(Icons.open_in_new,size:17),label:const Text('Реестр перевозчиков Алматы')),
            TextButton.icon(onPressed:()=>launchUrl(Uri.parse('https://aet.kz/ru/routes/')),icon:const Icon(Icons.open_in_new,size:17),label:const Text('Схемы маршрутов Алматыэлектротранс')),
            const SizedBox(height:4),Text(TransitService.stale?'Сохранённые данные · обновление необходимо':'Данные OpenStreetMap · покрытие может быть неполным'),
            const Text('Число номеров — фактическое покрытие OSM, не гарантия всех действующих городских маршрутов. Без точного расписания и GPS транспорта.'),
            if(snapshot.connectionState!=ConnectionState.done)const LinearProgressIndicator(),
            if(list.isEmpty)const Padding(padding:EdgeInsets.only(top:14),child:Text('Нет подходящих маршрутов в доступном наборе данных.')),
          ]));}
          final l=list[i-1];return Card(margin:const EdgeInsets.symmetric(horizontal:12,vertical:4),child:ListTile(
            leading:CircleAvatar(child:Icon(transitIcon(l.kind))),title:Text(l.partial?'${l.title} · участок':l.title),subtitle:Text('${l.stops.first.name} → ${l.stops.last.name}\n${l.stops.length} остановок${gps==null?'':' · ~${(distance(l)*1000).round()} м до остановки'}'),
            isThreeLine:true,trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>_LineScreen(line:l))),
          ));
        });
      })),
    ]))));
}
class _AetDirectory extends StatefulWidget{
  const _AetDirectory();
  @override State<_AetDirectory> createState()=>_AetDirectoryState();
}
class _AetDirectoryState extends State<_AetDirectory>{
  String query='';
  @override Widget build(BuildContext context){
    final data=AetCatalog.directions.where((d)=>'${d.ref} ${d.destination} ${d.stops.join(' ')}'.toLowerCase().contains(query)).toList();
    return Scaffold(appBar:AppBar(title:const Text('Алматыэлектротранс')),body:Column(children:[
      Padding(padding:const EdgeInsets.all(12),child:TextField(onChanged:(v)=>setState(()=>query=v.toLowerCase().trim()),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Номер или остановка'))),
      const Padding(padding:EdgeInsets.symmetric(horizontal:12),child:Text('Списки перевозчика без координат. Для навигации используются данные OSM и сопоставленные названия.')),
      TextButton(onPressed:()=>launchUrl(Uri.parse(AetCatalog.url)),child:const Text('Официальный источник')),
      Expanded(child:ListView.builder(itemCount:data.length,itemBuilder:(ctx,i){
        final d=data[i];
        return ExpansionTile(title:Text('${d.kind=='bus'?'Автобус':'Троллейбус'} №${d.ref}'),subtitle:Text('В сторону: ${d.destination}'),children:[
          for(var j=0;j<d.stops.length;j++)ListTile(dense:true,leading:Text('${j+1}'),title:Text(d.stops[j])),
        ]);
      })),
    ]));
  }
}
class _MetroStations extends StatelessWidget{
  const _MetroStations();
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Метро · линия A')),body:ListView(padding:const EdgeInsets.all(16),children:[
    Text('12 станций',style:Theme.of(context).textTheme.headlineSmall),
    const Text('Справочная схема. «Калкаман» открыт 1 декабря 2026 года. Координаты и поездки загружаются отдельно из OSM.'),
    for(var i=0;i<TransitService.metroStations.length;i++)ListTile(leading:CircleAvatar(child:Text('${i+1}')),title:Text(TransitService.metroStations[i])),
    TextButton(onPressed:()=>launchUrl(Uri.parse('https://www.gov.kz/org/almaty-upt/press/news/details/1341431?lang=ru')),child:const Text('Источник: акимат Алматы')),
  ]));
}
class _LineScreen extends StatelessWidget{
  final BusLine line;const _LineScreen({required this.line});
  @override Widget build(BuildContext context){
    final points=line.stops.map((s)=>s.point).toList();
    final color=Theme.of(context).colorScheme.primary;
    return Scaffold(appBar:AppBar(title:Text(line.title)),body:Column(children:[
      Expanded(flex:2,child:Stack(children:[
        FlutterMap(options:MapOptions(initialCenter:points.first,initialZoom:12,initialCameraFit:CameraFit.coordinates(coordinates:points,padding:const EdgeInsets.all(25),maxZoom:15)),children:[
          TileLayer(urlTemplate:'https://tile.openstreetmap.org/{z}/{x}/{y}.png',userAgentPackageName:'kz.cityway.cityway'),
          PolylineLayer(polylines:[Polyline(points:points,color:color,strokeWidth:4)]),
          MarkerLayer(markers:[for(final p in points)Marker(point:p,width:12,height:12,child:CircleAvatar(backgroundColor:color))]),
        ]),
        Positioned(bottom:4,right:4,child:Material(color:Colors.white,child:InkWell(onTap:()=>launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')),child:const Text('© OpenStreetMap contributors',style:TextStyle(fontSize:10,color:Colors.black))))),
      ])),
      Padding(padding:const EdgeInsets.all(8),child:Text(line.partial?'Неполный участок маршрута. Конечная остановка не подтверждена.':'Схема по остановкам, не точная геометрия дорог или тоннелей.')),
      Expanded(flex:3,child:ListView.builder(itemCount:line.stops.length,itemBuilder:(ctx,i)=>ListTile(leading:CircleAvatar(child:Text('${i+1}')),title:Text(line.stops[i].name),subtitle:line.stops[i].fromAet?const Text('Сопоставлено по списку Алматыэлектротранс'):null))),
    ]));
  }
}
