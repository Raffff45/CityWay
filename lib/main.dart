import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'city_fonts.dart';
import 'city_components.dart';
import 'city_effects.dart';
import 'city_wallet.dart';
import 'city_missions.dart';
import 'city_passport.dart';
import 'city_passport_screen.dart';
import 'city_shop.dart';
import 'city_logo.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'catalog_service.dart';
import 'map_groups.dart';
import 'personal_service.dart';
import 'personal_files.dart';
import 'gallery_album.dart';
import 'place_collections.dart';
import 'travel_tools.dart';
import 'backup_screen.dart';
import 'package:image_picker/image_picker.dart';
import 'catalog.dart';
import 'route_service.dart';
import 'guide_service.dart';
import 'guide_screen.dart';
import 'design_assets.dart';
import 'city_theme.dart';
import 'local_store.dart';
import 'city_onboarding.dart';

const purple = cityViolet;
const ink = cityInk;
const bg = Color(0xfff5f6fa);
const center = LatLng(43.25, 76.945);
const categories = ['Все', 'Рестораны', 'Кофе', 'Культура', 'Парки', 'Магазины', 'Отдых', 'Места'];
IconData categoryIcon(String c) => switch(c) {'Рестораны'=>Icons.restaurant_rounded,'Кофе'=>Icons.coffee_rounded,'Культура'=>Icons.museum_rounded,'Парки'=>Icons.park_rounded,'Магазины'=>Icons.shopping_bag_rounded,'Отдых'=>Icons.celebration_rounded,_=>Icons.place_rounded};
class Place {
  Place(this.data);
  final Map<String,dynamic> data;
  String get id => data['id'] as String;
  String get name => data['name'] as String;
  String get category => data['category'] as String;
  String get description => (data['description'] ?? '') as String;
  late final LatLng point=LatLng((data['lat'] as num).toDouble(),(data['lon'] as num).toDouble());
  late final String searchText='$name $address $description ${data['cuisine']??''}'.toLowerCase();
  String get address => (data['address'] ?? '') as String;
  String get hours => (data['hours'] ?? '') as String;
}
Future<void> main() async {WidgetsFlutterBinding.ensureInitialized(); final legacy=await SharedPreferences.getInstance(); final prefs=await LocalStore.open(legacy); runApp(CityWay(prefs:prefs));}
class CityWay extends StatefulWidget {
  const CityWay({super.key, required this.prefs}); final LocalStore prefs;
  @override State<CityWay> createState()=>_CityWayState();
}
class _CityWayState extends State<CityWay> {
  final navigatorKey=GlobalKey<NavigatorState>();
  Set<String> stitchPhotos=const {};
  Future<void> loadStitchPhotos() async {
    try {
      final manifest=await AssetManifest.loadFromAssetBundle(rootBundle);
      final available=manifest.listAssets().where((path)=>path.startsWith('assets/photos/stitch_')&&path.endsWith('.jpg'))
        .map((path)=>path.split('/').last.replaceFirst('.jpg','')).where(StitchPhotos.isKey).toSet();
      if(mounted&&available.isNotEmpty)setState(()=>stitchPhotos=available);
    } catch (_) { /* The optional illustration pack is not required to launch. */ }
  }
  OverlayEntry? celebrationEntry;
  final celebrated=<String>{};
  CityWallet wallet=CityWallet();
  CityReward? previewReward;
  final profileScroll=ScrollController();
  int tab=0; int profileSection=0; int feedSection=0; String galleryQuery=''; bool galleryPhotosOnly=false; bool galleryNewest=true; bool highRating=false; bool dark=false; late bool onboarded; late String name; bool entryComplete=false; bool showMapPlaces=false;
  late List<Place> places; late Set<String> favorites, visited; late List<String> stops;
  late Map<String,Place> placeIndex;
  int dataRevision=0;
  Object? filterKey;
  List<Place> filteredCache=[];
  List<Place>? _orderedSource;
  List<Place> _orderedCatalog=const [];
  bool? _orderedCurated;
  List<Place>? _clusterSource;
  Object? _clusterKey;
  List<MapGroup<Place>> _clusterCache=const [];
  List<Place> get orderedCatalog {
    final result=filtered;
    final curatedMode=sort=='Название'&&query.isEmpty&&category=='Все';
    if(identical(result,_orderedSource)&&_orderedCurated==curatedMode)return _orderedCatalog;
    final highlights=curatedMode?catalogHighlights.where(result.contains).toSet():<Place>{};
    _orderedSource=result;_orderedCurated=curatedMode;
    _orderedCatalog=List.unmodifiable([...highlights,...result.where((p)=>!highlights.contains(p))]);
    return _orderedCatalog;
  }
  List<MapGroup<Place>> get mapClusters {
    final result=filtered;
    final key=(showMapPlaces,selectedPlaceId,mapZoom.floor(),mapZoom<15);
    if(identical(_clusterSource,result)&&_clusterKey==key)return _clusterCache;
    final groups=groupMapPoints(visibleMapItems(result,enabled:showMapPlaces,selected:selectedPlaceId==null?null:find(selectedPlaceId!)),(p)=>p.point,mapZoom,keepSeparate:(p)=>p.id==selectedPlaceId,cellSize:mapZoom<15?72:54);
    _clusterSource=result;_clusterKey=key;_clusterCache=List.unmodifiable(groups);
    return _clusterCache;
  }
  int catalogProgress=0;
  final bundledIds=initialCatalog.map((p)=>p['id']).toSet();
  Map<String,String> visitDates={};
  String? tripDate;
  late List<Map<String,dynamic>> posts, reviews, savedRoutes;
  List<PlaceCollection> collections=[];
  List<String> recentPlaces=[];
  List<TravelExpense> expenses=[];
  int travelBudget=30000;
  String category='Все', query='', sort='Название'; bool onlyFavorites=false, loadingPlaces=false, locating=false, routing=false;
  String? photo; LatLng? gps; RoadRoute? road; RouteMode mode=RouteMode.walking;
  int routeRevision=0;
  String? selectedPlaceId;
  double? nearbyKm;
  bool onlyUnvisited=false;
  final gallerySearch=TextEditingController();
  final discoverScroll=ScrollController();
  final mapSearch=TextEditingController();
  final mapController=MapController(); final search=TextEditingController();
  LocalStore get prefs=>widget.prefs;
  List<Map<String,dynamic>> readMaps(String key){try{return (jsonDecode(prefs.getString(key)??'[]') as List).map((x)=>Map<String,dynamic>.from(x as Map)).toList();}catch(_){return [];}}
  @override void initState(){super.initState();readLocal();celebrated.addAll(unlockedAchievements());loadStitchPhotos();CityFonts.load().then((ready){if(ready&&mounted)setState((){});});}
  void readLocal(){dataRevision++;onboarded=prefs.getBool('onboarded')??false;name=prefs.getString('name')??'Путешественник';dark=prefs.getBool('dark')??false;photo=prefs.getString('avatar');mode=RouteService.personalMode(prefs.getString('mode'));places=<String,Place>{for(final p in readMaps('osm').map(Place.new)) p.id:p,for(final p in initialCatalog.map(Place.new)) p.id:p}.values.toList();placeIndex={for(final p in places)p.id:p};tripDate=GuideConfig.validDate(prefs.getString('trip_date'));try{visitDates=Map<String,String>.from(jsonDecode(prefs.getString('visit_dates')??'{}') as Map);}catch(_){visitDates={};}favorites=(prefs.getStringList('favorites')??[]).toSet();visited=(prefs.getStringList('visited')??[]).toSet();stops=prefs.getStringList('stops')??[];posts=readMaps('posts');reviews=readMaps('reviews');savedRoutes=readMaps('savedRoutes');collections=PlaceCollection.decode(prefs.getString('place_collections'));recentPlaces=RecentPlaces.normalize(prefs.getStringList('recent_places')??[]);expenses=TravelExpense.decode(prefs.getString('travel_expenses'));travelBudget=TravelExpense.readBudget(prefs.getString('travel_budget'));wallet=CityWallet.decode(prefs.getString('city_wallet'));if(collectCoins()>0){try{prefs.save({'city_wallet':wallet.encode()});}catch(e,st){FlutterError.reportError(FlutterErrorDetails(exception:e,stack:st,library:'CityWay wallet'));}}}
  @override void dispose(){celebrationEntry?.remove();celebrationEntry?.dispose();celebrationEntry=null;profileScroll.dispose();search.dispose();gallerySearch.dispose();discoverScroll.dispose();mapSearch.dispose();mapController.dispose();super.dispose();}
  void persist(){
    try {
      prefs.save({'name':name,'dark':dark,'onboarded':onboarded,'favorites':favorites.toList(),
        'visited':visited.toList(),'stops':stops,'posts':posts,'reviews':reviews,
        'savedRoutes':savedRoutes,'trip_date':tripDate,'visit_dates':jsonEncode(visitDates),'osm':places.where((p)=>p.id.startsWith('osm/')&&!bundledIds.contains(p.id)).map((p)=>p.data).toList(),
        'avatar':photo,'mode':mode.name,'place_collections':PlaceCollection.encode(collections),'recent_places':recentPlaces,'travel_expenses':TravelExpense.encode(expenses),'travel_budget':travelBudget.toString(),'city_wallet':wallet.encode()});
    } catch (e, st) {
      FlutterError.reportError(FlutterErrorDetails(exception:e,stack:st,library:'CityWay local storage'));
      WidgetsBinding.instance.addPostFrameCallback((_){
        if(mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content:Text('Не удалось сохранить данные на устройстве')));
      });
    }
  }
  Set<String> unlockedAchievements()=>{
    if(visited.isNotEmpty)'first-place',
    if(visited.length>=10)'ten-places',
    if(savedRoutes.isNotEmpty)'first-route',
    if(reviews.isNotEmpty)'first-review',
    if(reviews.any((r)=>r['photo'] is String))'photo-review',
    if(favorites.length>=5)'five-favorites',
    for(final threshold in [3,7,12,20,30,45,60,80,100])
      if(visited.length>=threshold)'level-$threshold',
  };
  void celebrate(){
    final overlay=navigatorKey.currentState?.overlay;
    if(overlay==null||!mounted||MediaQuery.disableAnimationsOf(overlay.context))return;
    final old=celebrationEntry;
    if(old!=null){old.remove();old.dispose();}
    final entry=OverlayEntry(builder:(_)=>const Positioned.fill(child:CityConfetti()));
    celebrationEntry=entry;
    overlay.insert(entry);
    HapticFeedback.lightImpact();
    Future<void>.delayed(const Duration(milliseconds:1350),(){
      if(celebrationEntry==entry){entry.remove();entry.dispose();celebrationEntry=null;}
    });
  }
  int collectCoins({bool trackDaily=false})=>wallet.collect(onboarded:onboarded,visits:visited,reviews:reviews,
    savedRoute:savedRoutes.isNotEmpty,
    photoPlaces:posts.where((p)=>GalleryAlbum.photos(p).isNotEmpty).map((p)=>p['place']).whereType<String>(),
    achievements:unlockedAchievements(),activityDate:trackDaily?DateTime.now():null);
  CityReward? reward(String id)=>cityRewards.where((r)=>r.id==id).firstOrNull;
  String displayedReward(String kind)=>previewReward?.kind==kind?previewReward!.id:wallet.active(kind);
  Color? get customAccent{final item=reward(displayedReward('theme'));return item==null?null:Color(item.color);}
  Future<void> openShop(BuildContext c) async {
    if(previewReward!=null)setState(()=>previewReward=null);
    final item=await Navigator.of(c).push<CityReward>(CityDetailRoute<CityReward>(reduced:MediaQuery.disableAnimationsOf(c),
      builder:(_)=>CityShop(wallet:wallet,onChanged:(){if(mounted){setState((){});persist();}})));
    if(!mounted||item==null)return;
    setState((){previewReward=item;tab=item.kind=='theme'?0:4;});
    WidgetsBinding.instance.addPostFrameCallback((_){
      if(!mounted||previewReward!=item)return;
      final controller=item.kind=='theme'?discoverScroll:profileScroll;
      if(controller.hasClients)controller.jumpTo(0);
    });
  }
  Future<void> confirmPreview(BuildContext c,CityReward item) async {
    if(previewReward!=item)return;
    if(wallet.owned.contains(item.id)){
      setState((){wallet.equip(item);previewReward=null;});
      persist();
      return;
    }
    if(wallet.balance<item.price)return;
    final ok=await showDialog<bool>(context:c,builder:(ctx)=>AlertDialog(
      title:Text('Купить «${item.name}»?'),
      content:Text('Спишется ${item.price} CityCoins. Предмет будет сохранён и применён.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Купить'))]));
    if(!mounted||ok!=true||previewReward!=item||!wallet.buy(item))return;
    setState(()=>previewReward=null);
    persist();
    if(c.mounted)notify(c,'Открыто: ${item.name}');
  }
  Widget tryOnBar(BuildContext c,CityReward item){
    final owned=wallet.owned.contains(item.id);
    final enough=wallet.balance>=item.price;
    return Material(color:colors(c).primaryContainer,child:Padding(
      padding:const EdgeInsets.fromLTRB(12,6,12,6),child:Column(mainAxisSize:MainAxisSize.min,children:[
        Row(children:[Icon(Icons.visibility_outlined,color:colors(c).onPrimaryContainer,size:18),
          const SizedBox(width:8),Expanded(child:Text('Примерка: ${item.name}',maxLines:1,overflow:TextOverflow.ellipsis,
            style:TextStyle(fontWeight:FontWeight.w800,color:colors(c).onPrimaryContainer))),
          IconButton(tooltip:'Отменить примерку',onPressed:()=>setState(()=>previewReward=null),icon:Icon(Icons.close,color:colors(c).onPrimaryContainer))]),
        Row(children:[Expanded(child:Text(owned?'Уже в инвентаре':enough?'Монеты пока не списаны':'Не хватает ${item.price-wallet.balance} монет',
          style:TextStyle(fontSize:11,color:colors(c).onPrimaryContainer))),
          TextButton(onPressed:()=>openShop(c),child:const Text('Магазин')),
          FilledButton(onPressed:owned||enough?()=>confirmPreview(c,item):null,
            child:Text(owned?'Применить':'Купить · ${item.price}')),
        ]),
      ])));
  }
  Widget coinButton(BuildContext c)=>Tooltip(message:'Магазин CityCoins',child:InkWell(
    borderRadius:BorderRadius.circular(20),onTap:()=>openShop(c),child:Padding(
      padding:const EdgeInsets.symmetric(horizontal:6,vertical:8),child:Row(mainAxisSize:MainAxisSize.min,children:[
        const CityCoin(size:20),const SizedBox(width:4),Text(wallet.balance.toString(),style:TextStyle(fontSize:12,fontWeight:FontWeight.w800,color:colors(c).onSurface))
      ]))));
  Future<void> openPassport(BuildContext c) async {
    final id=await Navigator.of(c).push<String>(CityDetailRoute<String>(
      reduced:MediaQuery.disableAnimationsOf(c),
      builder:(_)=>CityPassportScreen(wallet:wallet,name:name,onChanged:(){
        if(mounted){setState((){});persist();}
      })));
    if(!mounted||id==null||!c.mounted)return;
    final place=find(id);
    if(place!=null)detail(c,place);
  }
  Widget passportShortcut(BuildContext c){
    final scheme=colors(c);
    final count=passportCount(wallet.claimed);
    final pending=passportPending(wallet.claimed);
    return panel(c,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        Container(width:48,height:58,decoration:BoxDecoration(
          gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
            colors:[Color.lerp(scheme.primary,Colors.black,.55)!,scheme.primary]),
          borderRadius:BorderRadius.circular(10),border:Border.all(color:const Color(0xffcbb47c))),
          child:const Icon(Icons.public_rounded,color:Color(0xffffd990),size:28)),
        const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          title('Паспорт путешественника',size:19),
          muted(c,'$count из ${cityStamps.length} штампов')])),
        if(pending>0)pill(c,'$pending',icon:Icons.card_giftcard),
      ]),gap(12),
      LinearProgressIndicator(value:count/cityStamps.length,minHeight:7,borderRadius:BorderRadius.circular(8)),
      gap(8),SizedBox(width:double.infinity,child:OutlinedButton.icon(
        onPressed:()=>openPassport(c),icon:const Icon(Icons.auto_stories_outlined),
        label:Text(pending>0?'Открыть паспорт · есть награды':'Открыть паспорт'))),
    ]),radius:22);
  }
  void openMissions(BuildContext c){
    Navigator.of(c).push(CityDetailRoute<void>(
      reduced:MediaQuery.disableAnimationsOf(c),
      builder:(_)=>CityMissionsScreen(wallet:wallet,onChanged:(){
        if(mounted){setState((){});persist();}
      })));
  }
  Widget missionsShortcut(BuildContext c){
    final today=DateTime.now();
    final done=cityMissions.where((m)=>wallet.missionClaimed(m,today)).length;
    final pending=cityMissions.where((m)=>wallet.missionDone(m,today)&&!wallet.missionClaimed(m,today)).length;
    final daily=wallet.checkedIn(today);
    return panel(c,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        CircleAvatar(radius:23,backgroundColor:colors(c).primaryContainer,foregroundColor:colors(c).onPrimaryContainer,child:const Icon(Icons.local_fire_department_rounded,size:27)),
        const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          title('Задания дня',size:20),muted(c,'Серия: ${wallet.streak(today)} дней · $done/${cityMissions.length} наград')])),
        if(!daily||pending>0)pill(c,'+${(daily?0:15)+cityMissions.where((m)=>wallet.missionDone(m,today)&&!wallet.missionClaimed(m,today)).fold<int>(0,(sum,m)=>sum+m.coins)}',icon:Icons.card_giftcard),
      ]),gap(10),
      LinearProgressIndicator(value:done/cityMissions.length,minHeight:6,borderRadius:BorderRadius.circular(8)),
      gap(8),SizedBox(width:double.infinity,child:FilledButton.tonalIcon(
        onPressed:()=>openMissions(c),icon:const Icon(Icons.flag_outlined),label:Text(!daily||pending>0?'Забрать награды':'Открыть задания'))),
    ]),radius:22);
  }
  Widget walletCard(BuildContext c)=>panel(c,ListTile(contentPadding:EdgeInsets.zero,
    leading:const CityCoin(size:44),title:Row(children:[CityCount(value:wallet.balance,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),const SizedBox(width:5),const Text('CityCoins',style:TextStyle(fontWeight:FontWeight.w800,fontSize:17))]),
    subtitle:const Text('Темы, рамки и значки за открытия'),trailing:const Icon(Icons.shopping_bag_outlined),onTap:()=>openShop(c)));
  Widget framedAvatar(BuildContext c,{double size=76}){
    final item=reward(displayedReward('frame'));
    final tint=item==null?colors(c).primary:Color(item.color);
    return Container(padding:EdgeInsets.all(item==null?3:5),
      decoration:BoxDecoration(shape:BoxShape.circle,gradient:LinearGradient(
        begin:Alignment.topLeft,end:Alignment.bottomRight,
        colors:switch(item?.id){'aurora-frame'=>[const Color(0xff38d6c1),tint,const Color(0xffe781d8)],'ice-frame'=>[const Color(0xffd6fbff),tint,const Color(0xffadd8ff)],'rose-frame'=>[const Color(0xffffd7c7),tint,const Color(0xfff6acb3)],_=>[tint,tint.withValues(alpha:.65)]})),
      child:avatar(c,size:size));
  }
  void change(VoidCallback fn){
    if(!mounted)return;
    final before=unlockedAchievements();
    setState((){fn();dataRevision++;collectCoins(trackDaily:true);});
    persist();
    final newly=unlockedAchievements().difference(before).difference(celebrated);
    if(newly.isNotEmpty){celebrated.addAll(newly);celebrate();}
  }
  void invalidate(){road=null;routeRevision++;}
  Place? find(String id)=>placeIndex[id];
  void toggleVisited(Place p)=>change((){if(visited.remove(p.id)){visitDates.remove(p.id);}else{visited.add(p.id);visitDates[p.id]=DateTime.now().toIso8601String();}});
  List<Place> get visitHistory=>visited.map(find).whereType<Place>().toList()..sort((a,b)=>(visitDates[b.id]??'').compareTo(visitDates[a.id]??''));
  List<Place> get routeStops=>stops.map(find).whereType<Place>().toList();
  double distance(Place p)=>gps==null?0:Geolocator.distanceBetween(gps!.latitude,gps!.longitude,p.point.latitude,p.point.longitude)/1000;
  double? rating(Place p){final r=reviews.where((x)=>x['place']==p.id).toList();return r.isEmpty?null:r.fold<double>(0,(s,x)=>s+(x['rating'] as num).toDouble())/r.length;}
  List<Place> get filtered{
    final q=query.trim().toLowerCase();
    final key=(dataRevision,q,category,sort,highRating,onlyFavorites,onlyUnvisited,nearbyKm,gps?.latitude,gps?.longitude);
    if(filterKey==key)return filteredCache;
    final distances=<String,double>{};
    double cachedDistance(Place p)=>distances.putIfAbsent(p.id,()=>distance(p));
    final ratings=<String,double>{};
    final ratingCounts=<String,int>{};
    for(final r in reviews){if(r['place'] is String&&r['rating'] is num){final id=r['place'] as String;ratings[id]=(ratings[id]??0)+(r['rating'] as num).toDouble();ratingCounts[id]=(ratingCounts[id]??0)+1;}}
    double score(Place p)=>(ratings[p.id]??0)/(ratingCounts[p.id]??1);
    final list=places.where((p)=>(category=='Все'||p.category==category)&&(!highRating||score(p)>=4.7)&&(!onlyFavorites||favorites.contains(p.id))&&(!onlyUnvisited||!visited.contains(p.id))&&(nearbyKm==null||(gps!=null&&cachedDistance(p)<=nearbyKm!))&&(q.isEmpty||SearchWords.matches('${p.searchText} ${displayName(p)}',q))).toList();
    list.sort((a,b){final v=switch(sort){'Расстояние' when gps!=null=>cachedDistance(a).compareTo(cachedDistance(b)),'Оценка'=>score(b).compareTo(score(a)),_=>a.name.compareTo(b.name)};return v==0?a.id.compareTo(b.id):v;});
    filterKey=key;filteredCache=List.unmodifiable(list);return filteredCache;
  }
  void notify(BuildContext c,String s){if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(s)));}
  Future<void> locate(BuildContext c) async {if(locating)return;setState(()=>locating=true);try{if(!await Geolocator.isLocationServiceEnabled())throw Exception('Включите геолокацию');var p=await Geolocator.checkPermission();if(p==LocationPermission.denied)p=await Geolocator.requestPermission();if(p==LocationPermission.denied||p==LocationPermission.deniedForever)throw Exception('Нет разрешения на геолокацию');final pos=await Geolocator.getCurrentPosition(locationSettings:const LocationSettings(accuracy:LocationAccuracy.high,timeLimit:Duration(seconds:15)));if(!mounted)return;setState((){gps=LatLng(pos.latitude,pos.longitude);invalidate();});if(tab==1){try{mapController.move(gps!,14);}catch(_){}}}catch(e){if(c.mounted)notify(c,'Геолокация недоступна: $e');}finally{if(mounted)setState(()=>locating=false);}}
  Future<void> loadOsm(BuildContext c) async {
    if(loadingPlaces)return;
    if(places.length>=CatalogService.limit){notify(c,'Каталог уже содержит до 10 000 мест.');return;}
    setState((){loadingPlaces=true;catalogProgress=0;});
    try{
      final result=await CatalogService.download(onProgress:(done,total){if(mounted)setState(()=>catalogProgress=done);});
      if(!mounted)return;
      final incoming=result.places.where((p)=>!placeIndex.containsKey(p['id'])).take(max(0,CatalogService.limit-places.length)).map(Place.new).toList();
      change((){places.addAll(incoming);placeIndex.addAll({for(final p in incoming)p.id:p});});
      if(c.mounted)notify(c,'Добавлено: ${incoming.length}. Всего: ${places.length}. Секторы: ${result.completed}/${CatalogService.tileCount}.');
    }catch(e){if(c.mounted)notify(c,'Каталог не обновлён. Сохранённые места доступны. $e');}
    finally{if(mounted)setState(()=>loadingPlaces=false);}
  }
  Future<void> buildRoute(BuildContext c) async {
    if(routing||routeStops.isEmpty)return;
    setState(()=>routing=true);
    try{
      if(gps==null){await locate(c);if(gps==null||!mounted)return;}
      if(routeStops.isEmpty)return;
      final rev=routeRevision;final origin=gps!;final targets=routeStops.toList();
      final points=targets.map((p)=>p.point).toList();
      final actualMode=RouteService.personalMode(mode.name);
      final result=await RouteService.build(origin:origin,stops:points,mode:actualMode);
      if(!mounted||rev!=routeRevision)return;
      setState((){road=result;mode=actualMode;tab=1;selectedPlaceId=null;});
      WidgetsBinding.instance.addPostFrameCallback((_){if(mounted&&tab==1&&road==result)fitRoad();});
    }catch(e){if(c.mounted)notify(c,'Не удалось построить маршрут: $e');}
    finally{if(mounted)setState(()=>routing=false);}
  }
  Future<String?> pickPhoto(BuildContext c) async {try{final f=await ImagePicker().pickImage(source:ImageSource.gallery,maxWidth:900,maxHeight:900,imageQuality:70);if(f==null)return null;final b=await f.readAsBytes();if(b.length>1200000){if(c.mounted)notify(c,'Выберите фото меньше 1,2 МБ');return null;}return base64Encode(b);}catch(e){if(c.mounted)notify(c,'Не удалось открыть фото');return null;}}
  Widget welcome(BuildContext c)=>CityOnboarding(
    returning:onboarded,profileName:name,placeCount:places.length,initialDark:dark,
    pickAvatar:pickPhoto,
    onAppearance:(newAvatar,newDark){photo=newAvatar;dark=newDark;},
    initialInterests:(prefs.getStringList('guide_interests')??[]).toSet(),
    onFinish:(newName,interests){
      if(onboarded){setState(()=>entryComplete=true);return;}
      change((){name=newName;onboarded=true;entryComplete=true;});
      prefs.setStringList('guide_interests',interests.toList());
    },
  );
  Color markerColor(String cat)=>switch(cat){'Рестораны'=>const Color(0xffdb6b3c),'Кофе'=>const Color(0xff97643c),'Парки'=>const Color(0xff268a60),'Культура'=>const Color(0xff6759e8),'Магазины'=>const Color(0xff3776c3),'Отдых'=>const Color(0xffc54882),_=>const Color(0xff496881)};
  void updateQuery(String value){if(search.text!=value){search.value=TextEditingValue(text:value,selection:TextSelection.collapsed(offset:value.length));}if(mapSearch.text!=value){mapSearch.value=TextEditingValue(text:value,selection:TextSelection.collapsed(offset:value.length));}setState((){query=value;selectedPlaceId=null;});}
  void chooseCategory(String value)=>setState((){category=value;selectedPlaceId=null;});
  void resetFilters(){setState((){category='Все';sort='Название';onlyFavorites=false;onlyUnvisited=false;nearbyKm=null;highRating=false;selectedPlaceId=null;});updateQuery('');}
  void focusPlace(Place p){rememberPlace(p.id);setState((){selectedPlaceId=p.id;tab=1;});WidgetsBinding.instance.addPostFrameCallback((_){if(mounted&&tab==1){try{mapController.move(p.point,15);}catch(_){}}});}
  void surprise(BuildContext c){final list=filtered.where((p)=>!visited.contains(p.id)).toList();if(list.isEmpty){notify(c,'Нет новых мест в выбранной категории');return;}focusPlace(list[Random().nextInt(list.length)]);}
  Future<void> nearby(BuildContext c) async {
    final km=await showModalBottomSheet<double>(context:c,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[const ListTile(title:Text('Места рядом'),subtitle:Text('Расстояние по прямой от вашего GPS')),
      for(final n in [1.0,3.0,5.0,10.0])ListTile(leading:const Icon(Icons.near_me_outlined),title:Text('До ${n.toInt()} км'),onTap:()=>Navigator.pop(ctx,n)),ListTile(leading:const Icon(Icons.clear),title:const Text('Без ограничения'),onTap:()=>Navigator.pop(ctx,0.0))])));
    if(km==null||!mounted||!c.mounted)return;if(km==0){setState(()=>nearbyKm=null);return;}
    if(gps==null){if(!c.mounted)return;await locate(c);}if(!mounted||gps==null)return;
    setState((){nearbyKm=km;sort='Расстояние';selectedPlaceId=null;});
    if(tab==1){try{mapController.move(gps!,km<=1?15:km<=3?13:12);}catch(_){}}
  }
  void fitRoad(){final r=road;if(r==null)return;try{mapController.fitCamera(CameraFit.coordinates(coordinates:r.points,padding:const EdgeInsets.all(42),maxZoom:17));}catch(_){}}
  Future<void> quickRoute(BuildContext c,Place p,{RouteMode? preferredMode}) async {
    if(routing)return;
    if(stops.isNotEmpty&&(stops.length!=1||stops.first!=p.id)){
      final ok=await showDialog<bool>(context:c,builder:(ctx)=>AlertDialog(title:const Text('Новый маршрут?'),content:const Text('Текущий черновик будет заменён. Сохранённые маршруты останутся.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Построить'))]));
      if(ok!=true||!mounted||!c.mounted)return;
    }
    if(!c.mounted)return;
    change((){stops=[p.id];mode=RouteService.personalMode((preferredMode??mode).name);invalidate();tab=1;});await buildRoute(c);
  }
  IconData transportIcon(RouteMode m)=>switch(m){RouteMode.walking=>Icons.directions_walk,RouteMode.driving=>Icons.directions_car,RouteMode.bus=>Icons.directions_walk};
  String transportName(RouteMode m)=>switch(m){RouteMode.walking=>'Пешком',RouteMode.driving=>'На автомобиле',RouteMode.bus=>'Пешком'};
  Future<void> chooseDirections(BuildContext c,Place p) async {
    if(routing)return;
    final chosen=await showModalBottomSheet<RouteMode>(context:c,builder:(ctx)=>SafeArea(child:Padding(
      padding:const EdgeInsets.fromLTRB(16,0,16,16),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        title('Как добраться?'),gap(4),muted(ctx,displayName(p)),gap(8),
        for(final m in RouteService.personalModes)ListTile(leading:Icon(transportIcon(m),color:colors(ctx).primary),title:Text(transportName(m)),
          subtitle:Text(m==RouteMode.walking?'Пешеходный маршрут':'Маршрут по дорогам'),
          trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.pop(ctx,m)),
      ]),
    )));
    if(chosen!=null&&mounted&&c.mounted)await quickRoute(c,p,preferredMode:chosen);
  }
  void addToGuide(BuildContext c,Place p){
    if(stops.contains(p.id)){notify(c,'Место уже в путеводителе');return;}
    change((){stops.add(p.id);invalidate();});
    notify(c,'Место добавлено в путеводитель');
  }
  Future<void> copyPlaceAddress(BuildContext c,Place p) async {
    await Clipboard.setData(ClipboardData(text:p.address.isEmpty?'${p.point.latitude}, ${p.point.longitude}':p.address));
    if(c.mounted)notify(c,p.address.isEmpty?'Координаты скопированы':'Адрес скопирован');
  }
  void mapResults(BuildContext c){
    final list=filtered;
    showModalBottomSheet<void>(context:c,isScrollControlled:true,builder:(ctx)=>SafeArea(
      child:FractionallySizedBox(heightFactor:.78,child:Column(children:[
        Padding(padding:const EdgeInsets.fromLTRB(20,0,8,8),child:Row(children:[
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('Места Алматы',style:CityFonts.editorial(fontSize:23,color:colors(ctx).onSurface)),
            Text('Найдено: ${list.length} · $sort',style:TextStyle(color:colors(ctx).onSurfaceVariant,fontSize:12)),
          ])),IconButton(onPressed:()=>Navigator.pop(ctx),icon:const Icon(Icons.close),tooltip:'Закрыть список'),
        ])),
        if(list.isEmpty)Expanded(child:Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
          Icon(Icons.search_off_rounded,size:48,color:colors(ctx).primary),gap(10),const Text('Ничего не найдено'),
          gap(8),muted(ctx,'Попробуйте изменить запрос или фильтры.'),gap(12),
          FilledButton.tonal(onPressed:(){Navigator.pop(ctx);resetFilters();},child:const Text('Сбросить фильтры')),
        ])))) else Expanded(child:ListView.builder(padding:const EdgeInsets.fromLTRB(16,0,16,16),itemCount:list.length,itemBuilder:(itemContext,i){
          final p=list[i];
          return Padding(padding:const EdgeInsets.only(bottom:8),child:Material(color:colors(ctx).surfaceContainerLow,borderRadius:BorderRadius.circular(18),clipBehavior:Clip.antiAlias,
            child:ListTile(contentPadding:const EdgeInsets.symmetric(horizontal:10,vertical:5),
              leading:categoryTile(ctx,p,size:48),
              title:Text(displayName(p),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:14)),
              subtitle:Text([p.category,if(gps!=null)distanceText(p),if(p.address.isNotEmpty)p.address].join(' · '),maxLines:2,overflow:TextOverflow.ellipsis),
              trailing:const Icon(Icons.chevron_right),onTap:(){Navigator.pop(ctx);focusPlace(p);},
            )));
        })),
      ])),
    ));
  }
  Future<void> reviewDialog(BuildContext c,Place p,{int? initialRating}) async {
    final old=reviews.where((r)=>r['place']==p.id).firstOrNull;
    var text=old?['body'] as String? ?? '';
    int stars=initialRating??(old?['rating'] as num?)?.toInt()??5;
    String? image=old?['photo'] as String?;
    final result=await showDialog<Map<String,dynamic>>(context:c,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(
      title:const Text('Ваш отзыв'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(displayName(p),style:const TextStyle(fontWeight:FontWeight.w700)),gap(8),
        Wrap(children:[for(int i=1;i<=5;i++)IconButton(tooltip:'$i из 5',onPressed:()=>refresh(()=>stars=i),icon:Icon(i<=stars?Icons.star:Icons.star_border,color:Colors.orange))]),
        TextFormField(initialValue:text,onChanged:(v)=>text=v,maxLength:500,maxLines:3,decoration:const InputDecoration(hintText:'Ваши впечатления')),
        if(image!=null)...[ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.memory(base64Decode(image!),height:120,width:double.infinity,fit:BoxFit.cover)),TextButton(onPressed:()=>refresh(()=>image=null),child:const Text('Убрать фото'))],
        OutlinedButton.icon(onPressed:()async{final x=await pickPhoto(ctx);if(x!=null&&ctx.mounted)refresh(()=>image=x);},icon:const Icon(Icons.add_a_photo_outlined),label:const Text('Добавить фото')),
        gap(8),muted(ctx,'Отзыв хранится только на вашем устройстве.')
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),FilledButton(onPressed:(){if(text.trim().isEmpty){notify(ctx,'Напишите несколько слов о месте');return;}Navigator.pop(ctx,{'place':p.id,'rating':stars,'body':text.trim(),'photo':image,'date':DateTime.now().toIso8601String()});},child:const Text('Сохранить'))])));
    if(result!=null&&mounted)change((){reviews.removeWhere((r)=>r['place']==p.id);reviews.add(result);});
  }
  Future<void> deleteReview(BuildContext c,Map<String,dynamic> r) async {
    final ok=await showDialog<bool>(context:c,builder:(ctx)=>AlertDialog(title:const Text('Удалить отзыв?'),content:const Text('Ваш текст, оценка и фото будут удалены с устройства.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Удалить'))]));
    if(ok==true&&mounted)change(()=>reviews.remove(r));
  }
  Future<void> postDialog(BuildContext c,{Map<String,dynamic>? existing,Place? initialPlace}) async {
    var text=existing?['body']?.toString()??'';
    String? place=existing?['place']?.toString()??initialPlace?.id;
    var date=DateTime.tryParse(existing?['date']?.toString()??'')??DateTime.now();
    final images=GalleryAlbum.photos(existing??{}).toList();
    final result=await showDialog<Map<String,dynamic>>(context:c,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(
      title:Text(existing==null?'Новое впечатление':'Редактировать запись'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        OutlinedButton.icon(onPressed:()async{
          final chosen=await showModalBottomSheet<Place>(context:ctx,isScrollControlled:true,builder:(_)=>SafeArea(child:FractionallySizedBox(heightFactor:.8,child:_StopPicker(places:places))));
          if(chosen!=null&&ctx.mounted)refresh((){place=chosen.id;});
        },icon:const Icon(Icons.place_outlined),label:Text(place==null?'Выбрать место':find(place!)?.name??'Выбрать другое место')),
        ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.calendar_today_outlined),title:Text(date.toIso8601String().split('T').first),onTap:()async{final selected=await showDatePicker(context:ctx,initialDate:date,firstDate:DateTime(1900),lastDate:DateTime.now().add(const Duration(days:1)));if(selected!=null&&ctx.mounted)refresh(()=>date=selected);}),
        TextFormField(initialValue:text,onChanged:(v)=>text=v,maxLength:500,maxLines:4,decoration:const InputDecoration(hintText:'Что вам понравилось?')),
        if(images.isNotEmpty)SizedBox(height:108,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:images.length,separatorBuilder:(_,__)=>const SizedBox(width:8),itemBuilder:(context,i)=>Stack(children:[
          ClipRRect(borderRadius:BorderRadius.circular(10),child:GalleryPhoto(data:images[i],width:92,height:100,fit:BoxFit.cover,thumbnail:true)),
          Positioned(top:0,right:0,child:IconButton.filled(tooltip:'Удалить фото',onPressed:()=>refresh(()=>images.removeAt(i)),icon:const Icon(Icons.close,size:18))),
        ]))),
        OutlinedButton.icon(onPressed:images.length>=GalleryAlbum.maxPhotos?null:()async{final x=await pickPhoto(ctx);if(x!=null&&ctx.mounted)refresh((){if(images.length<GalleryAlbum.maxPhotos&&!images.contains(x))images.add(x);});},icon:const Icon(Icons.image_outlined),label:Text('Добавить фото (${images.length}/${GalleryAlbum.maxPhotos})'))
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),FilledButton(onPressed:(){
        if(place==null||(text.trim().isEmpty&&images.isEmpty)){notify(ctx,'Выберите место и добавьте заметку или фото');return;}
        Navigator.pop(ctx,{...?existing,'author':existing?['author']??name,'place':place,'body':text.trim(),...GalleryAlbum.fields(images),'date':date.toIso8601String(),if(existing!=null)'edited':DateTime.now().toIso8601String()});
      },child:const Text('Сохранить'))],
    )));
    if(result!=null&&mounted)change((){if(existing==null){posts.insert(0,result);}else{final index=posts.indexOf(existing);if(index>=0)posts[index]=result;}
      final id=result['place'] as String;visited.add(id);final saved=visitDates[id];final recorded=result['date'].toString();if(saved==null||recorded.compareTo(saved)>0)visitDates[id]=recorded;});
  }
  Future<void> saveRoute(BuildContext c,{Map<String,dynamic>? existing}) async {
    var value=existing?['name']?.toString()??'Прогулка по Алматы';
    final result=await showDialog<String>(context:c,builder:(ctx)=>AlertDialog(
      title:const Text('Сохранить маршрут'),content:TextFormField(initialValue:value,maxLength:70,onChanged:(v)=>value=v,decoration:const InputDecoration(labelText:'Название')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),FilledButton(onPressed:(){if(value.trim().isNotEmpty)Navigator.pop(ctx,value.trim());},child:const Text('Сохранить'))],
    ));
    if(result!=null&&mounted)change((){if(existing!=null){existing['name']=result;}else{savedRoutes.add({'name':result,'stops':List<String>.of(stops),'mode':mode.name,'tripDate':tripDate,'created':DateTime.now().toIso8601String()});}});
  }
  Future<void> deleteLocal(BuildContext c,String label,VoidCallback remove)async{
    final ok=await showDialog<bool>(context:c,builder:(ctx)=>AlertDialog(title:Text('Удалить $label?'),content:const Text('Это действие нельзя отменить.'),actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),
      FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Удалить')),
    ]));
    if(ok==true&&mounted)change(remove);
  }
  Future<void> editName(BuildContext c) async {
    var value=name;
    final result=await showDialog<String>(context:c,builder:(ctx)=>AlertDialog(
      title:const Text('Ваше имя'),
      content:TextFormField(initialValue:name,maxLength:40,onChanged:(v)=>value=v,decoration:const InputDecoration(labelText:'Имя')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),
        FilledButton(onPressed:(){if(value.trim().isNotEmpty)Navigator.pop(ctx,value.trim());},child:const Text('Сохранить'))],
    ));
    if(result!=null&&mounted)change(()=>name=result);
  }

  // Shared visual primitives used by all six screens.
  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey:navigatorKey,debugShowCheckedModeBanner:false, title:'CityWay', theme:cityTheme(false,accent:customAccent),
    darkTheme:cityTheme(true,accent:customAccent), themeMode:dark?ThemeMode.dark:ThemeMode.light,
    themeAnimationDuration:MediaQuery.maybeOf(context)?.disableAnimations==true?Duration.zero:const Duration(milliseconds:260),
    home:Builder(builder:(c)=>Stack(fit:StackFit.expand,children:[
      AnimatedSwitcher(duration:cityDuration(c,480),
        child:onboarded&&entryComplete?KeyedSubtree(key:const ValueKey('home'),child:home(c)):KeyedSubtree(key:const ValueKey('entry'),child:welcome(c))),
      const Positioned.fill(child:CitySplash()),
    ])),
  );
  ColorScheme colors(BuildContext c)=>Theme.of(c).colorScheme;
  Widget gap([double h=12])=>SizedBox(height:h);
  Widget title(String s,{double size=24})=>Text(s,style:CityFonts.headline(fontSize:size,fontWeight:FontWeight.w700,letterSpacing:-.2,height:1.17));
  Widget muted(BuildContext c,String s,{int? maxLines})=>Text(s,maxLines:maxLines,overflow:maxLines==null?null:TextOverflow.ellipsis,style:Theme.of(c).textTheme.bodySmall);
  Widget panel(BuildContext c,Widget child,{EdgeInsets padding=const EdgeInsets.all(12),double radius=24,Color? color})=>Container(
    padding:padding, decoration:BoxDecoration(color:color??colors(c).surface,borderRadius:BorderRadius.circular(radius),border:Border.all(color:colors(c).outlineVariant),boxShadow:dark?const []:const [BoxShadow(color:Color(0x0b292344),blurRadius:14,offset:Offset(0,5))]), child:child);
  Widget roundButton(BuildContext c,IconData icon,VoidCallback? action,{String? tooltip,double size=44})=>Material(
    color:colors(c).surface,shape:CircleBorder(side:BorderSide(color:colors(c).outlineVariant)),child:InkWell(customBorder:const CircleBorder(),onTap:action,child:Tooltip(message:tooltip??'',child:SizedBox(width:size,height:size,child:CityMotionIcon(icon:icon,color:colors(c).primary,size:21)))));
  Widget pill(BuildContext c,String label,{Color? color,Color? foreground,IconData? icon})=>Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),decoration:BoxDecoration(color:color??colors(c).primaryContainer,borderRadius:BorderRadius.circular(30)),child:Row(mainAxisSize:MainAxisSize.min,children:[if(icon!=null)...[Icon(icon,size:13,color:foreground??colors(c).onPrimaryContainer),const SizedBox(width:4)],Text(label,style:CityFonts.mono(fontSize:11,fontWeight:FontWeight.w600,color:foreground??colors(c).onPrimaryContainer))]));
  Widget demoAvatar(String key,{double size=36})=>ClipOval(child:Image.asset(localPhoto(key),width:size,height:size,fit:BoxFit.cover,cacheWidth:192,errorBuilder:(_,__,___)=>CircleAvatar(radius:size/2,child:Icon(Icons.person,size:size/2))));
  Widget avatar(BuildContext c,{double size=36})=>photo==null?demoAvatar('avatar',size:size):ClipOval(child:Image.memory(base64Decode(photo!),width:size,height:size,fit:BoxFit.cover,errorBuilder:(_,__,___)=>demoAvatar('avatar',size:size)));
  Widget brand(BuildContext c)=>Row(children:[
    panel(c,Row(mainAxisSize:MainAxisSize.min,children:[const CityLogo(size:30),const SizedBox(width:8),Text('CityWay',style:CityFonts.headline(fontSize:16,fontWeight:FontWeight.w700,height:1.375)),const SizedBox(width:2)]),padding:const EdgeInsets.symmetric(horizontal:12,vertical:4)),
    const Spacer(),coinButton(c),const SizedBox(width:4),roundButton(c,dark?Icons.light_mode_outlined:Icons.dark_mode_outlined,()=>change(()=>dark=!dark),tooltip:'Переключить тему',size:36),const SizedBox(width:8),GestureDetector(onTap:()=>setState(()=>tab=4),child:framedAvatar(c,size:30)),
  ]);
  Widget heading(BuildContext c,String label,{String? trailing,VoidCallback? onTap})=>Row(crossAxisAlignment:CrossAxisAlignment.center,children:[Expanded(child:title(label)),if(trailing!=null)TextButton(onPressed:onTap,child:Text(trailing,style:TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:colors(c).primary)))]);
  Widget home(BuildContext c){
    const order=[0,1,2,3,4];
    return Scaffold(
      body:SafeArea(child:Center(child:ConstrainedBox(
        constraints:const BoxConstraints(maxWidth:560),
        child:CityTabMotion(index:tab,children:[discover(c),mapPage(c),feed(c),routes(c),profile(c)]),
      ))),
      bottomNavigationBar:SafeArea(top:false,child:Padding(padding:const EdgeInsets.fromLTRB(10,4,10,8),child:Material(
        borderRadius:BorderRadius.circular(26),clipBehavior:Clip.antiAlias,
        elevation:4,shadowColor:colors(c).primary.withValues(alpha:.20),color:colors(c).surface,
        child:Center(heightFactor:1,child:ConstrainedBox(
          constraints:const BoxConstraints(maxWidth:560),
          child:Column(mainAxisSize:MainAxisSize.min,children:[
            if(previewReward!=null)tryOnBar(c,previewReward!),
            NavigationBar(
            animationDuration:MediaQuery.disableAnimationsOf(c)?Duration.zero:const Duration(milliseconds:320),
            selectedIndex:order.indexOf(tab),
            onDestinationSelected:(i)=>setState(()=>tab=order[i]),
            destinations:const [
              NavigationDestination(icon:Icon(Icons.explore_outlined),selectedIcon:Icon(Icons.explore),label:'Главная'),
              NavigationDestination(icon:Icon(Icons.map_outlined),selectedIcon:Icon(Icons.map),label:'Карта'),
              NavigationDestination(icon:Icon(Icons.photo_library_outlined),selectedIcon:Icon(Icons.photo_library),label:'Дневник'),
              NavigationDestination(icon:Icon(Icons.alt_route),selectedIcon:Icon(Icons.alt_route),label:'Маршруты'),
              NavigationDestination(icon:Icon(Icons.person_outline),selectedIcon:Icon(Icons.person),label:'Профиль'),
            ],
          ),]),
        )),
      ))),
    );
  }
  List<String> stitchKeys(Place p){
    if(stitchPhotos.isEmpty)return const [];
    return StitchPhotos.candidates(p.id,p.category,stitchPhotos);
  }
  String imageKey(Place p){
    final images=stitchKeys(p);
    if(images.isNotEmpty)return images.first;
    if(p.id=='kok_tobe_tower')return 'kok';
    if(p.id=='panfilov_park'||p.id=='cathedral')return 'park';
    final lower=p.name.toLowerCase();
    if(lower.contains('nedelka'))return 'coffee';
    if(lower.contains('saksaul'))return 'restaurant';
    final variant=p.id.codeUnits.fold<int>(0,(sum,code)=>sum+code)%2;
    return switch(p.category){
      'Кофе'=>variant==0?'coffee':'pastry',
      'Рестораны'=>variant==0?'restaurant':'pastry',
      'Парки'=>variant==0?'park':'picnic',
      'Отдых'=>variant==0?'kok':'evening',
      'Культура'=>variant==0?'review_40':'review_44',
      _=>'evening',
    };
  }
  List<String> galleryKeys(Place p){
    final images=stitchKeys(p);
    if(images.isNotEmpty)return images.take(3).toList(growable:false);
    final first=imageKey(p);
    final alternatives=switch(p.category){
      'Кофе'=>const ['coffee','pastry','restaurant'],
      'Рестораны'=>const ['restaurant','pastry','coffee'],
      'Парки'=>const ['park','picnic'],
      'Отдых'=>const ['kok','evening','review_35'],
      'Культура'=>const ['review_40','review_44','review_48'],
      _=>const ['evening'],
    };
    return <String>{first,...alternatives}.toList();
  }
  Widget picture(String key,{double height=144,double? width,double radius=16,bool network=false}){
    final mapped=switch(key){'mountain'=>'kok','interior'=>'restaurant','generic'||'gallery'=>'evening',_=>key};
    final isReviewImage=RegExp(r'^review_(0[1-9]|[1-4][0-9]|5[01])$').hasMatch(mapped); final path=generatedPhotoKeys.contains(mapped)||isReviewImage||stitchPhotos.contains(mapped)?localPhoto(mapped):localPhoto('evening');
    return ClipRRect(borderRadius:BorderRadius.circular(radius),child:Stack(children:[
      Image.asset(path,height:height,width:width??double.infinity,fit:BoxFit.cover,cacheWidth:height<=100?320:640,frameBuilder:(context,child,frame,sync){if(sync)return child;return SizedBox(height:height,width:width??double.infinity,child:AnimatedSwitcher(duration:cityDuration(context,240),child:frame==null?const CitySkeleton(key:ValueKey('loading')):KeyedSubtree(key:const ValueKey('photo'),child:child)));},errorBuilder:(context,error,stack)=>Container(height:height,width:width??double.infinity,color:const Color(0xffdedff3),child:const Icon(Icons.image_outlined,color:purple))),
      if(height>=100)Positioned(bottom:6,right:6,child:Container(padding:const EdgeInsets.symmetric(horizontal:6,vertical:3),decoration:BoxDecoration(color:const Color(0xb31b2032),borderRadius:BorderRadius.circular(20)),child:const Text('ИИ-иллюстрация',style:TextStyle(fontSize:9,color:Colors.white))))
    ]));
  }
  Widget placeImage(Place p,{double height=144,double? width,double radius=16})=>picture(imageKey(p),height:height,width:width,radius:radius);
  String distanceText(Place p)=>gps==null?'GPS не включён':distance(p)<1?'${(distance(p)*1000).round()} м':'${distance(p).toStringAsFixed(1)} км';
  String displayName(Place p)=>p.id=='osm/node/5247289512'?'Nedelka Coffee':p.id=='kok_tobe_tower'?'Кок-Тобе':p.name;
  String? get featuredId=>selectedPlaceId;
  Object? _recommendationKey;
  List<PersonalSuggestion> _recommendationCache=const [];
  List<PersonalSuggestion> get personalSuggestions {
    final interests=(prefs.getStringList('guide_interests')??[]).toSet();
    final key=(dataRevision,gps?.latitude,gps?.longitude,(interests.toList()..sort()).join('|'));
    if(_recommendationKey==key)return _recommendationCache;
    final result=PersonalService.recommend(
      catalog:places.map((p)=>GuideOption(p.id,displayName(p),p.category,p.point,favorite:favorites.contains(p.id),visited:visited.contains(p.id))).toList(),
      interests:interests,
      ratings:{for(final r in reviews)if(r['place'] is String&&r['rating'] is num)r['place'] as String:(r['rating'] as num).toDouble()},
      origin:gps,
    );
    _recommendationKey=key;_recommendationCache=List.unmodifiable(result);
    return _recommendationCache;
  }
  Widget personalRecommendations(BuildContext c){
    final suggested=personalSuggestions;
    if(suggested.isEmpty)return const SizedBox.shrink();
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      heading(c,'Рекомендуем вам',trailing:'Интересы',onTap:()=>editInterests(c)),muted(c,'На основе ваших интересов и активности'),gap(8),
      for(final item in suggested.take(3))if(find(item.place.id)!=null)
        Padding(padding:const EdgeInsets.only(bottom:8),child:panel(c,ListTile(contentPadding:EdgeInsets.zero,
          leading:categoryTile(c,find(item.place.id)!,size:48),
          title:Text(item.place.name,maxLines:1,overflow:TextOverflow.ellipsis),
          subtitle:Text(item.reason),trailing:const Icon(Icons.chevron_right),
          onTap:()=>detail(c,find(item.place.id)!)))),
      gap(12),
    ]);
  }
  Widget upcomingTrips(BuildContext c){
    final upcoming=PersonalService.upcoming(savedRoutes,DateTime.now());
    if(upcoming.isEmpty)return const SizedBox.shrink();
    return Padding(padding:const EdgeInsets.only(bottom:16),child:panel(c,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Icon(Icons.event_available,color:colors(c).primary),const SizedBox(width:8),Expanded(child:title('Ближайшие прогулки',size:19))]),
      for(final r in upcoming.take(3))ListTile(contentPadding:EdgeInsets.zero,
        title:Text(r['name'].toString()),subtitle:Text(PersonalService.dateLabel(r['tripDate'],DateTime.now())),
        trailing:IconButton(tooltip:'В календарь',onPressed:()=>exportTrip(c,r),icon:const Icon(Icons.calendar_month_outlined)),
        onTap:()=>openSavedTrip(r)),
    ])));
  }
  void openSavedTrip(Map<String,dynamic> r){
    final ids=(r['stops'] as List? ?? []).whereType<String>().toList();
    change((){stops=ids.where((id)=>find(id)!=null).toList();
      mode=RouteService.personalMode(r['mode']);
      tripDate=GuideConfig.validDate(r['tripDate']);invalidate();tab=3;});
    if(r['mode']=='bus')notify(context,'Старый маршрут открыт в пешем режиме. Можно выбрать авто.');
  }
  Future<void> exportTrip(BuildContext c,Map<String,dynamic> r)async{
    final date=GuideConfig.validDate(r['tripDate']);
    if(date==null){notify(c,'Сначала назначьте дату прогулки.');return;}
    try{
      final ids=(r['stops'] as List? ?? []).whereType<String>();
      final file=await PersonalFiles.writeCalendar(PersonalService.calendar(
        name:r['name'].toString(),date:date,places:ids.map(find).whereType<Place>().map(displayName).toList(),now:DateTime.now()));
      if(!c.mounted)return;
      await showDialog<void>(context:c,builder:(ctx)=>AlertDialog(title:const Text('Событие календаря'),
        content:Text('Файл .ics сохранён: $file\nОткройте его в календаре и подтвердите импорт. Напоминание зависит от настроек календаря.'),
        actions:[TextButton(onPressed:()async{await Clipboard.setData(ClipboardData(text:file));if(ctx.mounted)Navigator.pop(ctx);},child:const Text('Копировать путь')),
          FilledButton(onPressed:()async{try{final ok=await launchUrl(Uri.file(file));if(!ok&&ctx.mounted)notify(ctx,'Откройте файл .ics вручную.');}catch(_){if(ctx.mounted)notify(ctx,'Откройте файл .ics вручную.');}},child:const Text('Открыть'))]));
    }catch(e){if(c.mounted)notify(c,'Не удалось создать событие: $e');}
  }
  Future<void> openBackups(BuildContext c)async{
    final restored=await Navigator.of(c).push<bool>(MaterialPageRoute(builder:(_)=>BackupScreen(store:prefs)));
    if(restored!=true||!mounted)return;
    setState((){previewReward=null;readLocal();invalidate();tab=4;});
    if(c.mounted)notify(c,'Личные данные восстановлены.');
  }
  List<Place> get catalogHighlights {
    final food=places.where((p)=>p.category=='Рестораны'&&p.address.isNotEmpty).firstOrNull;
    final culture=find('theatre');
    return [if(food!=null)food,if(find('osm/node/5247289512')!=null)find('osm/node/5247289512')!,if(culture!=null)culture,if(find('panfilov_park')!=null)find('panfilov_park')!,if(find('kok_tobe_tower')!=null)find('kok_tobe_tower')!];
  }
  List<Place> get highlights=>['osm/node/5247289512','panfilov_park','kok_tobe_tower'].map(find).whereType<Place>().toList();
  void toggleFavorite(Place p)=>change(()=>favorites.contains(p.id)?favorites.remove(p.id):favorites.add(p.id));
  Widget ratingPill(BuildContext c,Place p)=>pill(c,rating(p)?.toStringAsFixed(1)??'—',color:cityAmber,foreground:ink,icon:Icons.star_rounded);
  Widget searchBar(BuildContext c,TextEditingController controller,String hint,{VoidCallback? submit})=>SizedBox(height:44,child:TextField(controller:controller,onChanged:updateQuery,onSubmitted:(_)=>submit?.call(),style:const TextStyle(fontSize:14),textAlignVertical:TextAlignVertical.center,decoration:InputDecoration(hintText:hint,hintStyle:TextStyle(fontSize:14,color:colors(c).onSurfaceVariant),prefixIcon:Icon(Icons.search,color:colors(c).primary,size:20),prefixIconConstraints:const BoxConstraints(minWidth:44),suffixIcon:Row(mainAxisSize:MainAxisSize.min,children:[if(query.isNotEmpty)IconButton(onPressed:()=>updateQuery(''),icon:const Icon(Icons.close,size:18),tooltip:'Очистить поиск'),IconButton(onPressed:()=>filterDialog(c),icon:const Icon(Icons.tune,size:20),tooltip:'Фильтры')]),suffixIconConstraints:const BoxConstraints(minWidth:40),contentPadding:EdgeInsets.zero)));
  Widget horizontalChips(List<Widget> items)=>SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[for(final item in items)Padding(padding:const EdgeInsets.only(right:8),child:item)]));
  Widget categoryChips(BuildContext c,{bool map=false})=>horizontalChips([for(final k in (map?['Все','Кофе','Парки','Рестораны','Культура','Отдых','Магазины','Места']:categories))CityChip(label:k=='Кофе'?'Кофейни':k,icon:k=='Все'?null:categoryIcon(k),selected:category==k,onTap:()=>chooseCategory(k))]);
  Future<void> filterDialog(BuildContext c) async {
    await showModalBottomSheet<void>(context:c,isScrollControlled:true,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>SafeArea(child:Padding(padding:const EdgeInsets.all(20),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[title('Фильтры'),gap(),Wrap(spacing:8,children:[FilterChip(label:const Text('Избранное'),selected:onlyFavorites,onSelected:(v){setState(()=>onlyFavorites=v);refresh((){});}),FilterChip(label:const Text('Новые для меня'),selected:onlyUnvisited,onSelected:(v){setState(()=>onlyUnvisited=v);refresh((){});}),FilterChip(label:const Text('Оценка 4.7+ (личная)'),selected:highRating,onSelected:(v){setState(()=>highRating=v);refresh((){});})]),ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.near_me_outlined),title:Text(nearbyKm==null?'Радиус поиска': 'До ${nearbyKm!.toInt()} км'),onTap:(){Navigator.pop(ctx);nearby(c);}),DropdownButton<String>(isExpanded:true,value:sort,items:[for(final s in ['Название','Расстояние','Оценка'])DropdownMenuItem(value:s,child:Text(s))],onChanged:(v){if(v==null)return;setState(()=>sort=v);refresh((){});if(v=='Расстояние'&&gps==null)locate(c);}),gap(),Row(children:[Expanded(child:OutlinedButton(onPressed:(){resetFilters();refresh((){});},child:const Text('Сбросить'))),const SizedBox(width:8),Expanded(child:FilledButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Готово')))])])))));
  }
  Widget dayHero(BuildContext c,{bool parallax=false})=>CityReveal(child:Container(
    clipBehavior:Clip.antiAlias,decoration:BoxDecoration(color:Color.lerp(colors(c).primary,Colors.black,.55),borderRadius:BorderRadius.circular(28)),
    child:Stack(children:[
      Positioned.fill(child:parallax?CityParallax(controller:discoverScroll,child:Image.asset(localPhoto('guide_almaty'),fit:BoxFit.cover,errorBuilder:(_,__,___)=>ColoredBox(color:colors(c).primary))):Image.asset(localPhoto('guide_almaty'),fit:BoxFit.cover,errorBuilder:(_,__,___)=>ColoredBox(color:colors(c).primary))),
      Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withValues(alpha:.12),Colors.black.withValues(alpha:.22),Color.lerp(colors(c).primary,Colors.black,.76)!.withValues(alpha:.96)],stops:const [0,.30,1])))),
      Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Wrap(spacing:8,runSpacing:6,children:[
          pill(c,'Алматы',color:Colors.black54,foreground:Colors.white,icon:Icons.location_on_outlined),
          InkWell(onTap:()=>openPassport(c),borderRadius:BorderRadius.circular(30),child:pill(c,'Паспорт ${passportCount(wallet.claimed)}/${cityStamps.length}',color:const Color(0xffe8bc68),foreground:const Color(0xff3b2800),icon:Icons.verified_outlined)),
        ]),
        const SizedBox(height:46),
        Text('Открой Алматы\nпо-своему',style:CityFonts.editorial(fontSize:30,color:Colors.white,height:1.13,letterSpacing:-.25)),
        gap(9),const Text('Создай маршрут, который подходит именно тебе.',style:TextStyle(color:Colors.white,fontSize:14,height:1.4)),
        gap(12),CityPressMotion(child:FilledButton.icon(onPressed:()=>openGuide(c),style:FilledButton.styleFrom(backgroundColor:Color.lerp(colors(c).primary,Colors.black,.25),foregroundColor:Colors.white),icon:const Icon(Icons.auto_awesome),label:const Text('Составить день'))),
      ])),
      const Positioned(right:8,bottom:8,child:Text('ИИ-иллюстрация',style:TextStyle(color:Colors.white70,fontSize:9))),
    ]),
  ));
  Widget discoveryRewards(BuildContext c){
    final today=DateTime.now();
    final missions=cityMissions.where((m)=>wallet.missionClaimed(m,today)).length;
    final stamps=passportCount(wallet.claimed);
    Widget tile(String label,String detail,IconData icon,double value,VoidCallback action,{bool gold=false}){
      final scheme=colors(c);
      final tint=gold?scheme.tertiary:scheme.primary;
      return Expanded(child:CityPressMotion(child:Material(
        color:scheme.surfaceContainerLow,borderRadius:BorderRadius.circular(20),
        child:InkWell(onTap:action,borderRadius:BorderRadius.circular(20),child:Padding(
          padding:const EdgeInsets.all(13),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Row(children:[CircleAvatar(radius:18,backgroundColor:gold?scheme.tertiaryContainer:scheme.primaryContainer,foregroundColor:gold?scheme.onTertiaryContainer:scheme.onPrimaryContainer,child:Icon(icon,size:20)),const Spacer(),Icon(Icons.chevron_right,color:tint,size:19)]),
            gap(10),Text(label,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:15)),
            gap(3),Text(detail,style:TextStyle(fontSize:11,color:scheme.onSurfaceVariant)),
            gap(10),LinearProgressIndicator(value:value,color:tint,borderRadius:BorderRadius.circular(8),minHeight:6),
          ]))))));
    }
    return Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
      tile('Миссии дня','$missions/${cityMissions.length} наград',Icons.local_fire_department_rounded,missions/cityMissions.length,()=>openMissions(c)),
      const SizedBox(width:10),
      tile('Паспорт','$stamps/${cityStamps.length} штампов',Icons.public_rounded,stamps/cityStamps.length,()=>openPassport(c),gold:true),
    ]);
  }
  Widget quickAction(BuildContext c,IconData icon,String label,VoidCallback action)=>Material(
    color:colors(c).surface,
    shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18),side:BorderSide(color:colors(c).outlineVariant)),
    child:InkWell(onTap:action,borderRadius:BorderRadius.circular(18),child:Padding(
      padding:const EdgeInsets.symmetric(horizontal:5,vertical:13),
      child:Column(mainAxisSize:MainAxisSize.min,children:[
        Container(width:42,height:42,decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[colors(c).primaryContainer,Color.lerp(colors(c).primaryContainer,colors(c).primary,.16)!]),borderRadius:BorderRadius.circular(14)),child:Icon(icon,size:22,color:colors(c).onPrimaryContainer)),
        gap(7),Text(label,textAlign:TextAlign.center,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:12)),
      ]),
    )),
  );
  void openCollection(String kind){
    resetFilters();
    setState((){category=kind;tab=0;});
    WidgetsBinding.instance.addPostFrameCallback((_){if(mounted&&discoverScroll.hasClients)discoverScroll.jumpTo(0);});
  }
  Widget moodCollections(BuildContext c){
    final collections=[
      ('Кофе','Кофейная пауза',Icons.coffee_rounded,'coffee'),
      ('Парки','На свежем воздухе',Icons.park_rounded,'picnic'),
      ('Культура','Вдохновение',Icons.museum_rounded,'review_40'),
      ('Рестораны','Вкусный день',Icons.restaurant_rounded,'restaurant'),
    ];
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      title('Какое сегодня настроение?',size:23),gap(4),muted(c,'Выбери идею — откроется подборка мест'),gap(10),
      LayoutBuilder(builder:(ctx,box)=>Wrap(spacing:10,runSpacing:10,children:[for(final item in collections)
        SizedBox(width:(box.maxWidth-10)/2,child:Material(color:colors(c).surface,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(20),side:BorderSide(color:colors(c).outlineVariant)),child:InkWell(borderRadius:BorderRadius.circular(20),onTap:()=>openCollection(item.$1),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Stack(children:[picture(item.$4,height:94,radius:13),Positioned(top:7,left:7,child:CityGlass(radius:11,child:Padding(padding:const EdgeInsets.all(7),child:Icon(item.$3,color:colors(c).primary,size:19)))),const Positioned(right:5,bottom:5,child:Text('ИИ',style:TextStyle(color:Colors.white,fontSize:9,shadows:[Shadow(color:Colors.black,blurRadius:4)])))]),gap(9),
          Text(item.$2,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:14,fontWeight:FontWeight.w800)),gap(3),muted(c,item.$1),
        ]))))),
      ])),
    ]);
  }
  Widget dailyDiscovery(BuildContext c){
    final ids=catalogHighlights.map((p)=>p.id).toList();
    final id=PersonalService.dailyPick(ids,DateTime.now());
    final p=id==null?null:find(id);
    if(p==null)return const SizedBox.shrink();
    return Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(
      gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[colors(c).primaryContainer,colors(c).surface]),borderRadius:BorderRadius.circular(24),border:Border.all(color:colors(c).outlineVariant)),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Icon(Icons.wb_sunny_outlined,color:colors(c).primary,size:19),const SizedBox(width:7),Expanded(child:Text('МЕСТО ДНЯ',style:TextStyle(fontSize:11,letterSpacing:1.1,color:colors(c).primary,fontWeight:FontWeight.w800))),if(visited.contains(p.id))const Icon(Icons.check_circle_outline,size:20)]),
        gap(12),Row(children:[categoryTile(c,p,size:64),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(displayName(p),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:19,fontWeight:FontWeight.w800)),gap(4),muted(c,p.category),if(p.address.isNotEmpty)muted(c,p.address,maxLines:2)]))]),
        gap(10),Row(children:[Expanded(child:FilledButton.tonalIcon(onPressed:()=>detail(c,p),icon:const Icon(Icons.explore_outlined),label:const Text('Открыть'))),const SizedBox(width:8),roundButton(c,favorites.contains(p.id)?Icons.bookmark:Icons.bookmark_border,()=>toggleFavorite(p),tooltip:'Избранное'),const SizedBox(width:8),roundButton(c,Icons.shuffle,(){resetFilters();surprise(c);},tooltip:'Случайное новое место')]),
      ]),
    );
  }
  Future<void> editInterests(BuildContext c)async{
    final selected=(prefs.getStringList('guide_interests')??[]).toSet();
    final result=await showModalBottomSheet<Set<String>>(context:c,isScrollControlled:true,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.all(20),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      title('Мои интересы'),gap(8),muted(ctx,'Подборки на главной и персональный гид учитывают эти настройки.'),gap(12),
      Wrap(spacing:8,runSpacing:6,children:[for(final item in guideCategories)FilterChip(label:Text(item),selected:selected.contains(item),onSelected:(value)=>refresh((){if(value){selected.add(item);}else{selected.remove(item);}}))]),
      gap(16),SizedBox(width:double.infinity,child:FilledButton(onPressed:selected.isEmpty?null:()=>Navigator.pop(ctx,{...selected}),child:const Text('Сохранить интересы'))),
    ])))));
    if(result!=null&&mounted){
      try{prefs.setStringList('guide_interests',result.toList());setState(()=>dataRevision++);if(c.mounted)notify(c,'Интересы обновлены');}
      catch(_){if(c.mounted)notify(c,'Не удалось сохранить интересы');}
    }
  }
  Widget monthlyChallenge(BuildContext c){
    const target=5;
    final count=PersonalService.monthlyPlaces(visitDates,visited,DateTime.now());
    final fraction=(count/target).clamp(0.0,1.0).toDouble();
    return panel(c,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[CircleAvatar(radius:22,backgroundColor:colors(c).primaryContainer,foregroundColor:colors(c).onPrimaryContainer,child:const Icon(Icons.flag_outlined)),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[title('5 мест за месяц',size:21),muted(c,'Личная цель · без соревнований')])),Text('$count / $target',style:TextStyle(color:colors(c).primary,fontWeight:FontWeight.w800))]),
      gap(12),TweenAnimationBuilder<double>(tween:Tween(begin:0,end:fraction),duration:MediaQuery.disableAnimationsOf(c)?Duration.zero:const Duration(milliseconds:450),builder:(ctx,value,_)=>LinearProgressIndicator(value:value,minHeight:8,borderRadius:BorderRadius.circular(10))),
      gap(8),muted(c,count>=target?'Цель выполнена!':'Осталось открыть ${target-count} мест. Считаем по последней сохранённой дате посещения.'),
      gap(6),TextButton.icon(onPressed:(){resetFilters();setState((){onlyUnvisited=true;tab=0;});},icon:const Icon(Icons.explore_outlined),label:const Text('Найти новые места')),
    ]),radius:24);
  }
  void rememberPlace(String id){
    final next=RecentPlaces.add(recentPlaces,id);
    if(recentPlaces.isNotEmpty&&recentPlaces.first==id)return;
    if(mounted)setState(()=>recentPlaces=next);
    try{prefs.setStringList('recent_places',next);}catch(_){/* History is optional; never block a place from opening. */}
  }
  Widget collectionShortcut(BuildContext c)=>panel(c,ListTile(contentPadding:EdgeInsets.zero,
    leading:CircleAvatar(backgroundColor:colors(c).primaryContainer,foregroundColor:colors(c).onPrimaryContainer,child:const Icon(Icons.collections_bookmark_outlined)),
    title:const Text('Мои коллекции',style:TextStyle(fontWeight:FontWeight.w800)),subtitle:Text(collections.isEmpty?'Создавай списки мест для будущих прогулок':'${collections.length} коллекций · личные подборки'),
    trailing:const Icon(Icons.chevron_right),onTap:()=>openCollections(c)),radius:20);
  Widget recentStrip(BuildContext c){
    final items=recentPlaces.map(find).whereType<Place>().take(10).toList();
    if(items.isEmpty)return const SizedBox.shrink();
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      heading(c,'Недавно смотрели',trailing:'Очистить',onTap:()async{
        final ok=await showDialog<bool>(context:c,builder:(ctx)=>AlertDialog(title:const Text('Очистить историю просмотра?'),content:const Text('Избранное, отзывы и галерея останутся.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Очистить'))]));
        if(ok==true&&mounted)change(()=>recentPlaces=[]);
      }),gap(8),
      SizedBox(height:124,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:items.length,separatorBuilder:(_,__)=>const SizedBox(width:8),itemBuilder:(ctx,i){
        final p=items[i];return SizedBox(width:126,child:Material(color:colors(c).surface,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18),side:BorderSide(color:colors(c).outlineVariant)),child:InkWell(borderRadius:BorderRadius.circular(18),onTap:()=>detail(c,p),child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[categoryTile(c,p,size:44),gap(8),Text(displayName(p),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:13,fontWeight:FontWeight.w700)),muted(c,p.category,maxLines:1)])))));
      })),gap(18),
    ]);
  }
  Future<PlaceCollection?> editCollection(BuildContext c,{PlaceCollection? old,Place? first})async{
    final controller=TextEditingController(text:old?.name??'');
    var icon=old?.style??0;
    final result=await showDialog<PlaceCollection>(context:c,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(
      title:Text(old==null?'Новая коллекция':'Редактировать коллекцию'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        TextField(controller:controller,maxLength:45,autofocus:true,onChanged:(_)=>refresh((){}),decoration:const InputDecoration(labelText:'Название',hintText:'Например, Куда сходить летом')),
        const SizedBox(height:8),const Text('Оформление'),gap(8),
        Wrap(spacing:8,runSpacing:8,children:[for(int i=0;i<collectionIcons.length;i++)ChoiceChip(label:Icon(collectionIcons[i],color:icon==i?colors(ctx).onPrimary:collectionColors[i]),selected:icon==i,onSelected:(_)=>refresh(()=>icon=i))]),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),FilledButton(onPressed:controller.text.trim().isEmpty?null:()=>Navigator.pop(ctx,PlaceCollection(id:old?.id??DateTime.now().microsecondsSinceEpoch.toString(),name:controller.text.trim(),style:icon,places:old?.places??[if(first!=null)first.id])),child:const Text('Сохранить'))],
    )));
    WidgetsBinding.instance.addPostFrameCallback((_){controller.dispose();});
    if(result==null||!mounted)return null;
    change((){collections=[for(final item in collections)if(item.id==result.id)result else item,if(old==null)result];});
    return result;
  }
  Future<void> chooseCollection(BuildContext c,Place p)async{
    final id=await showModalBottomSheet<String>(context:c,isScrollControlled:true,builder:(ctx)=>SafeArea(child:FractionallySizedBox(heightFactor:.65,child:Column(children:[
      Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[title('Добавить в коллекцию'),muted(ctx,displayName(p))])),
      Expanded(child:ListView.builder(itemCount:collections.length+1,itemBuilder:(ctx,i){
        if(i==0)return ListTile(leading:const Icon(Icons.add_circle_outline),title:const Text('Создать коллекцию'),onTap:()=>Navigator.pop(ctx,'new'));
        final item=collections[i-1];return ListTile(leading:Icon(collectionIcons[item.style],color:collectionColors[item.style]),title:Text(item.name),subtitle:Text('${item.places.length} мест'),trailing:item.places.contains(p.id)?const Icon(Icons.check_circle):const Icon(Icons.add),onTap:()=>Navigator.pop(ctx,item.id));
      })),
    ]))));
    if(id==null||!mounted||!c.mounted)return;
    if(id=='new'){final created=await editCollection(c,first:p);if(created!=null&&c.mounted)notify(c,'Коллекция создана');return;}
    final item=collections.where((x)=>x.id==id).firstOrNull;
    if(item==null)return;
    if(item.places.contains(p.id)){notify(c,'Место уже в коллекции');return;}
    change(()=>collections=collections.map((x)=>x.id==id?x.add(p.id):x).toList());
    if(c.mounted)notify(c,'Добавлено в «${item.name}»');
  }
  void openCollections(BuildContext c){
    Navigator.of(c).push(MaterialPageRoute<void>(builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>Scaffold(
      appBar:AppBar(title:const Text('Мои коллекции')),
      floatingActionButton:FloatingActionButton.extended(onPressed:()async{await editCollection(ctx);if(ctx.mounted)refresh((){});},icon:const Icon(Icons.add),label:const Text('Создать')),
      body:collections.isEmpty?Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
        Icon(Icons.collections_bookmark_outlined,size:68,color:colors(ctx).primary),gap(16),title('Собери свои любимые места',size:22),gap(8),muted(ctx,'Создай список для свидания, прогулки с друзьями или будущего путешествия.'),gap(16),FilledButton.icon(onPressed:()async{await editCollection(ctx);if(ctx.mounted)refresh((){});},icon:const Icon(Icons.add),label:const Text('Первая коллекция')),
      ]))):ListView.builder(padding:const EdgeInsets.fromLTRB(16,16,16,100),itemCount:collections.length,itemBuilder:(ctx,i){
        final item=collections[i];final tint=collectionColors[item.style];
        return Padding(padding:const EdgeInsets.only(bottom:12),child:panel(ctx,Row(children:[
          Container(width:56,height:56,decoration:BoxDecoration(color:tint.withValues(alpha:.15),borderRadius:BorderRadius.circular(18)),child:Icon(collectionIcons[item.style],size:28,color:tint)),
          const SizedBox(width:12),Expanded(child:InkWell(onTap:()async{await openCollectionDetail(ctx,item.id);if(ctx.mounted)refresh((){});},child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[title(item.name,size:18),muted(ctx,'${item.places.length} мест · ${item.places.where(visited.contains).length} посещено')]))),
          PopupMenuButton<String>(onSelected:(action)async{
            if(action=='edit'){await editCollection(ctx,old:item);}else{await deleteLocal(ctx,'коллекцию',()=>collections=collections.where((x)=>x.id!=item.id).toList());}
            if(ctx.mounted)refresh((){});
          },itemBuilder:(_)=>const [PopupMenuItem(value:'edit',child:Text('Редактировать')),PopupMenuItem(value:'delete',child:Text('Удалить'))]),
        ]),radius:22));
      }),
    ))));
  }
  Future<void> openCollectionDetail(BuildContext c,String id)async{
    final result=await Navigator.of(c).push<List<String>>(MaterialPageRoute(builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh){
      final item=collections.where((x)=>x.id==id).firstOrNull;
      if(item==null)return Scaffold(appBar:AppBar(title:const Text('Коллекция')));
      final list=item.places.map(find).whereType<Place>().toList();
      return Scaffold(appBar:AppBar(title:Text(item.name),actions:[IconButton(tooltip:'Редактировать',onPressed:()async{await editCollection(ctx,old:item);if(ctx.mounted)refresh((){});},icon:const Icon(Icons.edit_outlined))]),
        body:ListView(padding:const EdgeInsets.all(16),children:[
          panel(ctx,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[title('${list.length} мест',size:24),gap(6),muted(ctx,'Посещено: ${list.where((p)=>visited.contains(p.id)).length}'),gap(10),
            LinearProgressIndicator(value:list.isEmpty?0:list.where((p)=>visited.contains(p.id)).length/list.length,minHeight:7,borderRadius:BorderRadius.circular(8)),
          ]),radius:22),gap(12),
          FilledButton.tonalIcon(onPressed:()async{
            final chosen=await showModalBottomSheet<Place>(context:ctx,isScrollControlled:true,builder:(_)=>SafeArea(child:FractionallySizedBox(heightFactor:.8,child:_StopPicker(places:places,heading:'Добавить в коллекцию'))));
            if(chosen!=null&&mounted&&ctx.mounted){change(()=>collections=collections.map((x)=>x.id==id?x.add(chosen.id):x).toList());refresh((){});}
          },icon:const Icon(Icons.add_location_alt_outlined),label:const Text('Добавить место')),gap(12),
          if(list.isEmpty)muted(ctx,'Коллекция пока пуста. Добавь первое место.'),
          for(final p in list)Padding(padding:const EdgeInsets.only(bottom:8),child:panel(ctx,ListTile(contentPadding:EdgeInsets.zero,leading:categoryTile(ctx,p,size:48),title:Text(displayName(p)),subtitle:Text(visited.contains(p.id)?'Посещено':p.category),onTap:()=>detail(ctx,p),trailing:IconButton(tooltip:'Удалить из коллекции',onPressed:(){change(()=>collections=collections.map((x)=>x.id==id?x.remove(p.id):x).toList());refresh((){});},icon:const Icon(Icons.close))),radius:18)),
        ]),
        bottomNavigationBar:SafeArea(child:Padding(padding:const EdgeInsets.all(16),child:Row(children:[
          Expanded(child:FilledButton.icon(onPressed:list.isEmpty?null:()=>Navigator.pop(ctx,list.map((p)=>p.id).toList()),icon:const Icon(Icons.alt_route),label:const Text('В маршрут'))),
          const SizedBox(width:8),IconButton.outlined(tooltip:'Копировать список',onPressed:list.isEmpty?null:()async{await Clipboard.setData(ClipboardData(text:'${item.name}\n${list.map((p)=>displayName(p)).join('\n')}'));if(ctx.mounted)notify(ctx,'Список скопирован');},icon:const Icon(Icons.copy)),
        ]))),
      );
    })));
    if(result==null||!mounted||!c.mounted)return;
    final ok=await showDialog<bool>(context:c,builder:(ctx)=>AlertDialog(title:const Text('Создать маршрут из коллекции?'),content:Text('Будет создан черновик из ${result.length} мест. Предыдущий черновик заменится, сохранённые маршруты останутся.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Создать'))]));
    if(ok!=true||!mounted||!c.mounted)return;
    change((){stops=result;tripDate=null;invalidate();tab=3;});
    Navigator.of(c).pop();
  }
  void openTravelCalendar(BuildContext c){
    Navigator.of(c).push<Map<String,dynamic>>(MaterialPageRoute(builder:(ctx)=>TravelCalendar(
      routes:savedRoutes,placeName:(id)=>find(id)?.name??'Место',
      onDateChanged:(route,date)=>change(()=>route['tripDate']=date),
      onExport:(ctx,route)=>exportTrip(ctx,route),
    ))).then((route){if(route!=null&&mounted)openSavedTrip(route);});
  }
  void openExpenses(BuildContext c){
    Navigator.of(c).push(MaterialPageRoute<void>(builder:(_)=>TravelExpenses(
      initial:expenses,budget:travelBudget,
      onChanged:(items,budget)=>change((){expenses=items;travelBudget=budget;}),
    )));
  }
  Widget travelTools(BuildContext c){
    final now=DateTime.now();
    final total=TravelExpense.total(TravelExpense.forMonth(expenses,now));
    final upcoming=PersonalService.upcoming(savedRoutes,now).length;
    return Row(children:[
      Expanded(child:toolTile(c,Icons.calendar_month_outlined,'Календарь','$upcoming впереди',const Color(0xff7660cb),()=>openTravelCalendar(c))),
      const SizedBox(width:10),
      Expanded(child:toolTile(c,Icons.account_balance_wallet_outlined,'Расходы','${TravelExpense.money(total)} ₸ за месяц',const Color(0xff328b73),()=>openExpenses(c))),
    ]);
  }
  Widget toolTile(BuildContext c,IconData icon,String label,String subtitle,Color tint,VoidCallback onTap)=>Material(
    color:colors(c).surface,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(20),side:BorderSide(color:colors(c).outlineVariant)),
    child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(20),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Container(width:40,height:40,decoration:BoxDecoration(color:tint.withValues(alpha:.15),borderRadius:BorderRadius.circular(13)),child:Icon(icon,color:dark?Color.lerp(tint,Colors.white,.45):tint)),const Spacer(),Icon(Icons.arrow_outward,size:16,color:colors(c).onSurfaceVariant)]),gap(9),
      Text(label,style:const TextStyle(fontSize:15,fontWeight:FontWeight.w800)),gap(3),muted(c,subtitle,maxLines:1),
    ]))));
  Widget discover(BuildContext c){
    final list=orderedCatalog;
    final showHero=query.isEmpty&&category=='Все'&&!onlyFavorites&&!onlyUnvisited&&!highRating&&nearbyKm==null;
    return Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(16,12,16,10),child:Column(children:[
        brand(c),gap(12),searchBar(c,search,'Найти место, адрес или кухню'),
      ])),
      Expanded(child:ListView.builder(
        key:const PageStorageKey('discover-list'),controller:discoverScroll,
        padding:const EdgeInsets.fromLTRB(20,4,20,24),
        itemCount:list.length+2,
        itemBuilder:(ctx,i){
          if(i==0){return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            if(showHero)...[
              muted(c,'Привет, $name!'),gap(4),Text('Готов к новым открытиям?',style:CityFonts.headline(fontSize:22)),gap(16),dayHero(c,parallax:true),gap(18),heading(c,'Категории',trailing:'На карте',onTap:()=>setState(()=>tab=1)),gap(8),categoryChips(c),gap(16),CityStagger(index:1,child:discoveryRewards(c)),gap(16),personalRecommendations(c),upcomingTrips(c),gap(12),walletCard(c),gap(12),
              Row(children:[
                Expanded(child:CityPressMotion(child:CityStagger(index:0,child:quickAction(c,Icons.map_outlined,'Карта',()=>setState(()=>tab=1))))),const SizedBox(width:8),
                Expanded(child:CityPressMotion(child:CityStagger(index:1,child:quickAction(c,Icons.alt_route,'Мой гид',()=>setState(()=>tab=3))))),const SizedBox(width:8),
                Expanded(child:CityPressMotion(child:CityStagger(index:2,child:quickAction(c,Icons.bookmark_border,'Избранное',(){setState((){profileSection=1;tab=4;});})))),
              ]),gap(18),collectionShortcut(c),gap(12),travelTools(c),gap(16),dailyDiscovery(c),gap(16),recentStrip(c),moodCollections(c),gap(18),
            ],
            if(showHero)...[panel(c,ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.storage_outlined),title:Text('Каталог · ${places.length} мест'),subtitle:Text(loadingPlaces?'Проверено секторов: $catalogProgress/${CatalogService.tileCount}':'До 10 000 объектов · OpenStreetMap'),trailing:loadingPlaces?const SizedBox(width:22,height:22,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.sync),onTap:loadingPlaces?null:()=>loadOsm(c))),gap(12)],if(!showHero)...[heading(c,'Категории'),gap(6),categoryChips(c),gap(6)],
            horizontalChips([
              CityChip(label:'Личный рейтинг 4.7+',icon:Icons.star_outline,selected:highRating,secondary:true,onTap:()=>setState(()=>highRating=!highRating)),
              CityChip(label:'Избранное',icon:Icons.bookmark_border,selected:onlyFavorites,secondary:true,onTap:()=>setState(()=>onlyFavorites=!onlyFavorites)),
              CityChip(label:nearbyKm==null?'Рядом':'До ${nearbyKm!.toInt()} км',icon:Icons.near_me_outlined,selected:nearbyKm!=null,secondary:true,onTap:()=>nearby(c)),
              CityChip(label:sort,icon:Icons.sort,secondary:true,onTap:()=>filterDialog(c)),
            ]),gap(12),
            Row(children:[Expanded(child:title(showHero?'Исследуй Алматы':'Результаты')),muted(c,'${list.length} мест')]),gap(12),
          ]);}
          if(i==list.length+1){return Column(children:[
            if(list.isEmpty)...[const Icon(Icons.search_off,size:42),gap(),const Text('Нет подходящих мест'),TextButton(onPressed:resetFilters,child:const Text('Сбросить фильтры'))],
            TextButton.icon(onPressed:loadingPlaces?null:()=>loadOsm(c),icon:const Icon(Icons.sync),label:Text(loadingPlaces?'Обновляем…':'Обновить каталог OSM')),
            muted(c,'© OpenStreetMap contributors · оценки личные'),
          ]);}
          return Padding(key:ValueKey(list[i-1].id),padding:const EdgeInsets.only(bottom:12),child:CityStagger(index:i-1,child:placeCard(c,list[i-1])));
        },
      )),
    ]);
  }
  Widget categoryTile(BuildContext c,Place p,{double size=64}){final tint=markerColor(p.category);return Container(width:size,height:size,decoration:BoxDecoration(color:tint.withValues(alpha:dark ? 0.23 : 0.12),borderRadius:BorderRadius.circular(size*.28)),child:Icon(categoryIcon(p.category),size:size*.43,color:dark?Color.lerp(tint,Colors.white,.45):tint));}
  Widget placeCard(BuildContext c,Place p){
    final scheme=colors(c);
    return Material(color:scheme.surface,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(24),side:BorderSide(color:scheme.outlineVariant.withValues(alpha:.65))),clipBehavior:Clip.antiAlias,
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        InkWell(onTap:()=>detail(c,p),child:Stack(children:[
          placeImage(p,height:138,radius:0),
          Positioned(top:10,left:10,right:10,child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Flexible(child:Wrap(spacing:5,runSpacing:5,children:[
              pill(c,p.category,color:scheme.surface,foreground:scheme.onSurface,icon:categoryIcon(p.category)),
              if(visited.contains(p.id))pill(c,'Посещено',color:scheme.primaryContainer,foreground:scheme.onPrimaryContainer,icon:Icons.check),
            ])),
            const Spacer(),
            Material(color:scheme.surface,shape:const CircleBorder(),child:IconButton(
              tooltip:'Избранное',onPressed:()=>toggleFavorite(p),
              icon:CityMotionIcon(icon:favorites.contains(p.id)?Icons.bookmark:Icons.bookmark_border,color:scheme.primary))),
          ])),
        ])),
        Padding(padding:const EdgeInsets.fromLTRB(14,12,14,12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          InkWell(onTap:()=>detail(c,p),borderRadius:BorderRadius.circular(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Expanded(child:Text(displayName(p),maxLines:2,overflow:TextOverflow.ellipsis,style:CityFonts.editorial(fontSize:20,color:scheme.onSurface,height:1.15))),
              if(rating(p)!=null)...[const SizedBox(width:6),ratingPill(c,p)],
            ]),
            gap(7),Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Icon(Icons.location_on_outlined,size:16,color:scheme.onSurfaceVariant),const SizedBox(width:5),
              Expanded(child:Text(p.address.isEmpty?'Адрес не указан':p.address,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:scheme.onSurfaceVariant,fontSize:12))),
              if(gps!=null)...[const SizedBox(width:6),Text(distanceText(p),style:CityFonts.mono(fontSize:12,color:scheme.primary))],
            ]),
          ])),
          gap(12),Row(children:[
            Expanded(child:FilledButton.tonalIcon(onPressed:()=>focusPlace(p),icon:const Icon(Icons.map_outlined,size:16),label:const Text('На карте'))),
            const SizedBox(width:8),Expanded(child:OutlinedButton.icon(onPressed:routing?null:()=>chooseDirections(c,p),icon:const Icon(Icons.directions,size:16),label:const Text('Маршрут'))),
          ]),
        ])),
      ]));
  }
  double mapZoom=13;
  void toggleMapPlaces(){setState(()=>showMapPlaces=!showMapPlaces);}

  void openMapGroup(BuildContext c,MapGroup<Place> group){
    if(mapZoom<16.5){
      try{mapController.move(group.center,min(17.0,mapZoom+2));}catch(_){}
      return;
    }
    showModalBottomSheet<void>(context:c,isScrollControlled:true,builder:(ctx)=>SafeArea(child:FractionallySizedBox(heightFactor:.65,
      child:ListView.builder(itemCount:group.items.length,itemBuilder:(_,i){
        final p=group.items[i];
        return ListTile(leading:Icon(categoryIcon(p.category)),title:Text(displayName(p)),subtitle:Text(p.address),onTap:(){Navigator.pop(ctx);focusPlace(p);});
      }))));
  }
  Marker placeMarker(BuildContext c,Place p,{required bool preview}){
    final scheme=colors(c);
    final selected=!preview&&p.id==selectedPlaceId;
    final tint=markerColor(p.category);
    final name=displayName(p);
    return Marker(point:p.point,width:preview?28:selected?138:36,height:preview?28:selected?42:36,
      child:GestureDetector(onTap:preview?null:()=>focusPlace(p),child:CitySelectedPin(
        key:ValueKey('${p.id}-$selected'),animate:selected,
        child:preview?CircleAvatar(backgroundColor:scheme.primary,foregroundColor:scheme.onPrimary,child:Text('${routeStops.indexOf(p)+1}')):
          Semantics(button:true,label:name,selected:selected,child:Container(
            alignment:Alignment.center,
            decoration:BoxDecoration(color:selected?scheme.primary:scheme.surface,borderRadius:BorderRadius.circular(24),
              border:Border.all(color:selected?scheme.onPrimary:Color.lerp(tint,scheme.surface,.3)!,width:selected?2:1.5),
              boxShadow:const [BoxShadow(color:Colors.black26,blurRadius:5,offset:Offset(0,2))]),
            child:Row(mainAxisSize:MainAxisSize.min,children:[
              Icon(categoryIcon(p.category),size:selected?18:17,color:selected?scheme.onPrimary:(dark?Color.lerp(tint,Colors.white,.45):tint)),
              if(selected)...[const SizedBox(width:6),Flexible(child:Text(name,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:11,fontWeight:FontWeight.w800,color:scheme.onPrimary)))],
            ]),
          )),
      )));
  }
  Widget cityMap(BuildContext c,{bool preview=false}){
    final groups=preview||tab!=1?<MapGroup<Place>>[]:mapClusters;
    final items=preview?routeStops:groups.where((g)=>g.items.length==1).map((g)=>g.items.single).toList();
    return FlutterMap(key:preview?ValueKey('preview-${stops.join(',')}-${gps?.latitude}-${gps?.longitude}'):const ValueKey('city-map'),mapController:preview?null:mapController,options:MapOptions(initialCenter:preview&&routeStops.isNotEmpty?routeStops.first.point:center,initialZoom:13,initialCameraFit:preview&&routeStops.length>1?CameraFit.coordinates(coordinates:[if(gps!=null)gps!,...routeStops.map((p)=>p.point)],padding:const EdgeInsets.all(30),maxZoom:15):null,onTap:preview?null:(_,__){if(selectedPlaceId!=null)setState(()=>selectedPlaceId=null);},onPositionChanged:preview?null:(camera,gesture){if(camera.zoom.floor()!=mapZoom.floor()||(camera.zoom>=15)!=(mapZoom>=15)){setState(()=>mapZoom=camera.zoom);}else{mapZoom=camera.zoom;}}),children:[
      ColorFiltered(colorFilter:ColorFilter.matrix(dark?darkMapMatrix:lightMapMatrix),child:TileLayer(urlTemplate:'https://tile.openstreetmap.org/{z}/{x}/{y}.png',userAgentPackageName:'kz.cityway.cityway')),
      if(road!=null)PolylineLayer(polylines:[Polyline(points:road!.points,strokeWidth:5,color:colors(c).primary,borderStrokeWidth:1,borderColor:Colors.white)]),
      MarkerLayer(markers:[
        for(final group in groups.where((g)=>g.items.length>1))Marker(point:group.center,width:44,height:44,child:GestureDetector(
          onTap:()=>openMapGroup(c,group),child:Container(alignment:Alignment.center,
            decoration:BoxDecoration(shape:BoxShape.circle,color:colors(c).primary,border:Border.all(color:colors(c).surface,width:3),boxShadow:const [BoxShadow(color:Colors.black26,blurRadius:5)]),
            child:Text('${group.items.length}',style:TextStyle(color:colors(c).onPrimary,fontWeight:FontWeight.w800,fontSize:13))))),
        for(final p in items)placeMarker(c,p,preview:preview),
        if(gps!=null)Marker(point:gps!,width:26,height:26,child:CitySelectedPin(key:const ValueKey('gps-pin'),child:Container(decoration:BoxDecoration(shape:BoxShape.circle,color:colors(c).primary,border:Border.all(color:Colors.white,width:3),boxShadow:[BoxShadow(color:colors(c).primary.withValues(alpha:.4),blurRadius:8,spreadRadius:4)]))))])
    ]);
  }
  Widget attribution(BuildContext c)=>Material(color:colors(c).surface,child:InkWell(onTap:()=>launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')),child:const Padding(padding:EdgeInsets.symmetric(horizontal:4,vertical:2),child:Text('© OpenStreetMap',style:TextStyle(fontSize:9)))));
  void zoomMap(double delta){
    try{final camera=mapController.camera;mapController.move(camera.center,(camera.zoom+delta).clamp(3.0,19.0).toDouble());}catch(_){}
  }
  void routeInstructions(BuildContext c){
    final r=road;if(r==null)return;
    showModalBottomSheet<void>(context:c,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.all(16),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      title('Ваш маршрут'),gap(8),Text('${transportName(mode)} · ${r.km.toStringAsFixed(1)} км · ~${(r.seconds/60).ceil()} мин'),gap(8),
      ConstrainedBox(constraints:const BoxConstraints(maxHeight:300),child:ListView(shrinkWrap:true,children:[for(int i=0;i<routeStops.length;i++)ListTile(leading:CircleAvatar(child:Text('${i+1}')),title:Text(displayName(routeStops[i])),subtitle:Text(routeStops[i].address))])),
      muted(ctx,'Время в пути приблизительное. Пошаговая навигация и пробки не учитываются.'),gap(10),
      SizedBox(width:double.infinity,child:FilledButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Готово'))),
    ]))));
  }
  Widget mapPage(BuildContext c){
    final selected=selectedPlaceId==null?null:find(selectedPlaceId!);
    final r=road;
    return LayoutBuilder(builder:(ctx,limits){
      final compact=limits.maxHeight<380;
      return Column(children:[
        Padding(padding:const EdgeInsets.fromLTRB(12,8,12,5),child:Column(children:[
          searchBar(c,mapSearch,'Найти место на карте',submit:(){if(filtered.isNotEmpty){FocusScope.of(c).unfocus();focusPlace(filtered.first);}}),
          if(!compact&&showMapPlaces)...[gap(8),categoryChips(c,map:true)],
        ])),
        Expanded(child:Stack(children:[
          Positioned.fill(child:cityMap(c)),
          Positioned(top:10,left:10,right:10,child:Align(alignment:Alignment.topLeft,child:Wrap(spacing:8,runSpacing:6,children:[
            FilledButton.tonalIcon(
              key:const ValueKey('map-layer-toggle'),onPressed:toggleMapPlaces,
              icon:Icon(showMapPlaces?Icons.layers_clear_outlined:Icons.layers_outlined,size:19),
              label:Text(showMapPlaces?'Скрыть места':'Показать места'),
              style:FilledButton.styleFrom(backgroundColor:showMapPlaces?colors(c).primary:colors(c).surface,foregroundColor:showMapPlaces?colors(c).onPrimary:colors(c).onSurface,elevation:2,minimumSize:const Size(0,42)),
            ),
            CityGlass(radius:16,child:InkWell(borderRadius:BorderRadius.circular(16),onTap:()=>mapResults(c),child:Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:12),child:Row(mainAxisSize:MainAxisSize.min,children:[
              Icon(Icons.list_alt,size:17,color:colors(c).primary),const SizedBox(width:6),Text('${filtered.length} мест',style:const TextStyle(fontWeight:FontWeight.w700,fontSize:12)),
            ])))),
          ]))),
          if(!compact)Positioned(right:10,bottom:30,child:Column(children:[
            roundButton(c,Icons.add,()=>zoomMap(1),tooltip:'Увеличить'),gap(6),
            roundButton(c,Icons.remove,()=>zoomMap(-1),tooltip:'Уменьшить'),gap(10),
            roundButton(c,Icons.my_location,locating?null:()=>locate(c),tooltip:'Моё местоположение'),
          ])),
          Positioned(bottom:4,right:5,child:attribution(c)),
        ])),
        if(!compact)ConstrainedBox(constraints:BoxConstraints(maxHeight:limits.maxHeight*.48),child:SingleChildScrollView(
          padding:const EdgeInsets.fromLTRB(12,8,12,8),child:Column(mainAxisSize:MainAxisSize.min,children:[
            if(r!=null)panel(c,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Row(children:[Icon(transportIcon(mode),color:colors(c).primary),const SizedBox(width:8),Expanded(child:Text('${r.km.toStringAsFixed(1)} км · ${(r.seconds/60).ceil()} мин',style:const TextStyle(fontSize:19,fontWeight:FontWeight.w800))),IconButton(onPressed:fitRoad,icon:const Icon(Icons.fit_screen),tooltip:'Весь маршрут'),IconButton(onPressed:()=>setState(()=>road=null),icon:const Icon(Icons.close),tooltip:'Закрыть маршрут')]),
              if(r.schematic)muted(c,'Приблизительно · без расписания'),
              TextButton.icon(onPressed:()=>routeInstructions(c),icon:const Icon(Icons.list_alt),label:const Text('Детали поездки')),
            ]),radius:20)
            else if(selected!=null)CityReveal(key:ValueKey(selected.id),child:panel(c,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
                InkWell(onTap:()=>detail(c,selected),child:placeImage(selected,height:104,width:94,radius:16)),
                const SizedBox(width:12),
                Expanded(child:InkWell(onTap:()=>detail(c,selected),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  Text(selected.category,style:TextStyle(color:colors(c).primary,fontWeight:FontWeight.w800,fontSize:11)),
                  gap(5),Text(displayName(selected),maxLines:2,overflow:TextOverflow.ellipsis,style:CityFonts.editorial(fontSize:20,color:colors(c).onSurface,height:1.15)),
                  gap(5),muted(c,selected.address.isEmpty?'Адрес не указан':selected.address,maxLines:2),
                  if(gps!=null)...[gap(4),Text(distanceText(selected),style:CityFonts.mono(fontSize:12,color:colors(c).primary))],
                  if(rating(selected)!=null)...[gap(4),ratingPill(c,selected)],
                ]))),
                IconButton(visualDensity:VisualDensity.compact,onPressed:()=>setState(()=>selectedPlaceId=null),icon:const Icon(Icons.close),tooltip:'Закрыть место'),
              ]),gap(10),Row(children:[
                Expanded(child:FilledButton.icon(onPressed:routing?null:()=>chooseDirections(c,selected),icon:const Icon(Icons.directions,size:18),label:Text(routing?'Расчёт…':'Маршрут'))),
                const SizedBox(width:8),Expanded(child:OutlinedButton(onPressed:()=>detail(c,selected),child:const Text('Подробнее'))),
              ]),
              Row(mainAxisAlignment:MainAxisAlignment.end,children:[
                TextButton.icon(onPressed:()=>addToGuide(c,selected),icon:Icon(stops.contains(selected.id)?Icons.check_circle:Icons.playlist_add,size:18),label:const Text('В гид')),
                IconButton(onPressed:()=>toggleFavorite(selected),icon:Icon(favorites.contains(selected.id)?Icons.bookmark:Icons.bookmark_border),tooltip:'Избранное'),
              ]),
            ]),radius:24))
            else Row(children:[
              Expanded(child:TextButton.icon(onPressed:()=>mapResults(c),icon:const Icon(Icons.list),label:const Text('Список мест'))),
              Expanded(child:TextButton.icon(onPressed:()=>surprise(c),icon:const Icon(Icons.auto_awesome),label:const Text('Удиви меня'))),
            ]),
          ]),
        )),
      ]);
    });
  }
  Widget page(BuildContext c,List<Widget> children,{Widget? footer,ScrollController? controller})=>Column(children:[Container(padding:const EdgeInsets.fromLTRB(16,12,16,12),decoration:BoxDecoration(border:Border(bottom:BorderSide(color:colors(c).outlineVariant))),child:brand(c)),Expanded(child:ListView(controller:controller,padding:const EdgeInsets.all(16),children:children)),if(footer!=null)Material(color:colors(c).surface,elevation:2,child:Padding(padding:const EdgeInsets.fromLTRB(16,10,16,10),child:footer))]);
  void detail(BuildContext c,Place p){
    rememberPlace(p.id);
    Navigator.of(c).push(CityDetailRoute<void>(reduced:MediaQuery.disableAnimationsOf(c),builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>Scaffold(
      body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),child:Column(children:[
        Container(padding:const EdgeInsets.fromLTRB(16,12,16,12),decoration:BoxDecoration(border:Border(bottom:BorderSide(color:colors(ctx).outlineVariant))),child:Row(children:[roundButton(ctx,Icons.arrow_back,()=>Navigator.pop(ctx),size:40,tooltip:'Назад'),const SizedBox(width:8),Expanded(child:Text(displayName(p),textAlign:TextAlign.center,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:16,fontWeight:FontWeight.w700))),const SizedBox(width:8),roundButton(ctx,favorites.contains(p.id)?Icons.bookmark:Icons.bookmark_border,(){toggleFavorite(p);refresh((){});},tooltip:'Избранное')])),
        Expanded(child:ListView(padding:const EdgeInsets.all(16),children:[
          CityGallery(keys:galleryKeys(p),image:(key,h,r)=>picture(key,height:h,radius:r),badge:Row(mainAxisSize:MainAxisSize.min,children:[ratingPill(ctx,p),const SizedBox(width:4),muted(ctx,'${reviews.where((r)=>r['place']==p.id).length} отзывов')])),
          gap(12),muted(ctx,'Тематические ИИ-иллюстрации, не фото заведения'),gap(10),Row(children:[Expanded(child:Text(displayName(p),style:CityFonts.editorial(fontSize:28,color:colors(ctx).onSurface,height:1.18))),if(gps!=null)Text(distanceText(p),style:CityFonts.mono(fontSize:13,fontWeight:FontWeight.w600,color:colors(ctx).primary))]),gap(6),Text(p.category,style:TextStyle(color:colors(ctx).primary,fontWeight:FontWeight.w700)),gap(8),Text(p.description,style:TextStyle(color:colors(ctx).onSurfaceVariant,fontSize:14,height:1.43)),gap(12),
          panel(ctx,Column(children:[infoRow(ctx,Icons.location_on_outlined,'Адрес',p.address.isEmpty?'Не указан в каталоге':p.address),Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:()=>copyPlaceAddress(ctx,p),icon:const Icon(Icons.copy,size:17),label:Text(p.address.isEmpty?'Скопировать координаты':'Скопировать адрес'))),const Divider(height:24),infoRow(ctx,Icons.schedule,'График работы',p.hours.isEmpty?'Не указан':p.hours),if(p.data['cuisine']?.toString().isNotEmpty==true)...[const Divider(height:24),infoRow(ctx,Icons.restaurant_menu,'Кухня',p.data['cuisine'].toString())]]),radius:16),gap(12),
          Row(children:[Expanded(child:FilledButton.icon(onPressed:(){Navigator.pop(ctx);chooseDirections(c,p);},icon:const Icon(Icons.directions,size:18),label:const Text('Построить маршрут'))),const SizedBox(width:8),OutlinedButton(onPressed:(){change((){if(!stops.contains(p.id)){stops.add(p.id);invalidate();}});Navigator.pop(ctx);setState(()=>tab=3);},child:const Text('В прогулку'))]),gap(8),
          Row(children:[Expanded(child:OutlinedButton.icon(onPressed:(){toggleVisited(p);refresh((){});},icon:Icon(visited.contains(p.id)?Icons.check_circle:Icons.check_circle_outline,size:18),label:Text(visited.contains(p.id)?'Посещено':'Посетил'))),const SizedBox(width:8),Expanded(child:OutlinedButton.icon(onPressed:(){Navigator.pop(ctx);focusPlace(p);},icon:const Icon(Icons.map_outlined,size:18),label:const Text('На карте')))]),gap(12),OutlinedButton.icon(onPressed:()=>chooseCollection(ctx,p),icon:const Icon(Icons.collections_bookmark_outlined),label:const Text('Добавить в коллекцию')),gap(8),OutlinedButton.icon(onPressed:()async{await postDialog(ctx,initialPlace:p);if(ctx.mounted)refresh((){});},icon:const Icon(Icons.add_a_photo_outlined),label:const Text('Добавить в мою галерею')),gap(24),title('Личные отзывы и оценки',size:22),gap(12),
          panel(ctx,Row(children:[Container(width:90,padding:const EdgeInsets.symmetric(vertical:16),decoration:BoxDecoration(color:const Color(0xffffeee0),borderRadius:BorderRadius.circular(16)),child:Column(children:[const Icon(Icons.star_rounded,color:Color(0xff934b00)),Text(rating(p)?.toStringAsFixed(1)??'—',style:CityFonts.mono(fontSize:26,fontWeight:FontWeight.w600,color:ink)),const Text('/ 5.0',style:TextStyle(fontSize:12,color:ink))])),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Ваша оценка',style:TextStyle(fontWeight:FontWeight.w700)),muted(ctx,'Нажмите, чтобы оценить место'),gap(6),Wrap(spacing:2,children:[for(int i=1;i<=5;i++)InkWell(onTap:()async{await reviewDialog(ctx,p,initialRating:i);if(ctx.mounted)refresh((){});},child:Icon(i<=(rating(p)??0)?Icons.star:Icons.star_border,color:cityAmber,size:25))])]))])),gap(12),
          for(final r in reviews.where((r)=>r['place']==p.id))Padding(padding:const EdgeInsets.only(bottom:12),child:personalReviewCard(ctx,r,onChanged:()=>refresh((){}))),
          if(reviews.where((r)=>r['place']==p.id).isEmpty)...[
            panel(ctx,muted(ctx,'Пока нет личных отзывов. Оцените место первым.')),gap(12),
          ],
          TextButton(onPressed:()async{await reviewDialog(ctx,p);if(ctx.mounted)refresh((){});},child:const Text('Написать / изменить отзыв')),
          gap(12),reviewInspiration(ctx,p.category),
          if(p.id.startsWith('osm/'))TextButton(onPressed:()=>launchUrl(Uri.parse('https://www.openstreetmap.org/${p.id.substring(4)}')),child:const Text('Источник OpenStreetMap')),
        ]))
      ]))))))));
  }
  List<int> reviewImages(String category)=>switch(category){
    'Кофе'=>[1,2,3,4,5,6,7,8,9,10,11,12,21,22,23,27],
    'Рестораны'=>[13,14,15,16,17,18,19,20,24,25,26],
    'Парки'=>[28,29,30,31,32,34,36,38,39,49],
    'Отдых'=>[33,35,37,39],
    'Культура'=>[40,41,42,43,44,45,46,47,48,50,51],
    _=>[28,33,44,49,51],
  };
  Widget reviewPhoto(int id,{double height=150})=>ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.asset(
    'assets/photos/review_${id.toString().padLeft(2,'0')}.jpg',height:height,width:double.infinity,fit:BoxFit.cover,
    cacheWidth:960,errorBuilder:(_,__,___)=>picture('evening',height:height,radius:14),
  ));
  Widget reviewInspiration(BuildContext c,String category){
    final ids=reviewImages(category);
    return panel(c,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      title('Идеи для фотоотзыва',size:20),gap(4),muted(c,'Примеры оформления · не отзывы посетителей и не подтверждённые фото этого места.'),gap(10),
      SizedBox(height:145,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:ids.length,separatorBuilder:(_,__)=>const SizedBox(width:8),itemBuilder:(ctx,i)=>SizedBox(width:205,child:reviewPhoto(ids[i],height:145)))),
    ]),radius:20);
  }
  Widget personalReviewCard(BuildContext c,Map<String,dynamic> r,{VoidCallback? onChanged,bool showPlace=false}){
    final p=find(r['place'].toString());
    final date=r['date']?.toString().split('T').first;
    final stars=(r['rating'] as num?)?.toInt()??0;
    return panel(c,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[avatar(c,size:40),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(name,style:const TextStyle(fontWeight:FontWeight.w800)),muted(c,date??'Личный отзыв'),
      ])),PopupMenuButton<String>(onSelected:(action)async{
        if(action=='edit'&&p!=null){await reviewDialog(c,p);}
        if(action=='delete'&&c.mounted){await deleteReview(c,r);}
        if(c.mounted)onChanged?.call();
      },itemBuilder:(_)=>[if(p!=null)const PopupMenuItem(value:'edit',child:Text('Изменить')),const PopupMenuItem(value:'delete',child:Text('Удалить'))])]),
      if(showPlace&&p!=null)TextButton(onPressed:()=>detail(c,p),child:Text(displayName(p))),
      gap(5),Row(children:[for(int i=1;i<=5;i++)Icon(i<=stars?Icons.star_rounded:Icons.star_border_rounded,color:cityAmber,size:19)]),gap(8),Text(r['body'].toString()),
      if(r['photo'] is String)...[gap(10),ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.memory(base64Decode(r['photo'] as String),height:180,width:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox.shrink()))],
    ]),radius:18);
  }
  Widget infoRow(BuildContext c,IconData icon,String label,String value)=>Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,color:colors(c).primary,size:21),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[muted(c,label),gap(3),Text(value,style:const TextStyle(fontWeight:FontWeight.w700))]))]);
  List<Map<String,dynamic>> get galleryEntries{
    final q=galleryQuery.trim().toLowerCase();
    final list=posts.where((p){
      final place=find(p['place'].toString());
      return (!galleryPhotosOnly||GalleryAlbum.photos(p).isNotEmpty)&&
        (q.isEmpty||'${place?.name??''} ${place?.category??''} ${p['body']??''} ${p['date']??''}'.toLowerCase().contains(q));
    }).toList();
    list.sort((a,b)=>galleryNewest?(b['date']??'').toString().compareTo((a['date']??'').toString()):(a['date']??'').toString().compareTo((b['date']??'').toString()));
    return list;
  }
  Widget galleryImage(BuildContext c,Map<String,dynamic> p,{double height=140}){
    final images=GalleryAlbum.photos(p);
    if(images.isNotEmpty){
      try{return Image.memory(base64Decode(images.first),height:height,width:double.infinity,fit:BoxFit.cover,cacheWidth:600,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined)));}
      catch(_){return const Center(child:Icon(Icons.broken_image_outlined));}
    }
    return Container(height:height,color:colors(c).surfaceContainerHighest,child:Center(child:Icon(Icons.notes_outlined,size:38,color:colors(c).primary)));
  }
  void galleryDetail(BuildContext c,Map<String,dynamic> p){
    final place=find(p['place'].toString());
    final images=GalleryAlbum.photos(p);
    Navigator.of(c).push(CityDetailRoute<void>(reduced:MediaQuery.disableAnimationsOf(c),builder:(ctx)=>Scaffold(
      appBar:AppBar(title:const Text('Моё воспоминание')),
      body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),child:ListView(padding:const EdgeInsets.all(16),children:[
        if(images.isNotEmpty)GalleryPhotoStrip(images:images),
        gap(16),Text(place==null?'Алматы':displayName(place),style:CityFonts.editorial(fontSize:29,color:colors(ctx).onSurface,height:1.18)),gap(8),muted(ctx,p['date']?.toString().split('T').first??'Дата не указана'),gap(14),panel(ctx,Text(p['body'].toString(),style:const TextStyle(fontSize:16,height:1.55)),padding:const EdgeInsets.all(18)),gap(20),
        if(place!=null)OutlinedButton.icon(onPressed:()=>detail(ctx,place),icon:const Icon(Icons.place_outlined),label:const Text('Открыть место')),
        OutlinedButton.icon(onPressed:()async{Navigator.pop(ctx);await postDialog(c,existing:p);},icon:const Icon(Icons.edit_outlined),label:const Text('Редактировать')),
        TextButton.icon(onPressed:()async{await deleteLocal(ctx,'запись',()=>posts.remove(p));if(ctx.mounted&&!posts.contains(p))Navigator.pop(ctx);},icon:const Icon(Icons.delete_outline),label:const Text('Удалить')),
        TextButton.icon(onPressed:()async{await Clipboard.setData(ClipboardData(text:'${place?.name??'Алматы'}\n${p['date']?.toString().split('T').first??''}\n${p['body']}'));if(ctx.mounted)notify(ctx,'Запись скопирована');},icon:const Icon(Icons.copy),label:const Text('Копировать заметку')),
      ]))),
    )));
  }
  Widget feed(BuildContext c){
    final entries=galleryEntries;
    return CustomScrollView(key:const PageStorageKey('personal-gallery'),slivers:[
      SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,12,20,8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        brand(c),gap(16),
        CityReveal(child:Container(clipBehavior:Clip.antiAlias,decoration:BoxDecoration(borderRadius:BorderRadius.circular(28),color:colors(c).primary),
          child:Stack(children:[
            Positioned.fill(child:Image.asset(localPhoto('guide_walk'),fit:BoxFit.cover,errorBuilder:(_,__,___)=>ColoredBox(color:colors(c).primary))),
            Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black26,Colors.black.withValues(alpha:.86)])))),
            Padding(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              pill(c,'Личный архив',color:Colors.white24,foreground:Colors.white,icon:Icons.lock_outline),
              gap(32),Text('Мой фотодневник',style:CityFonts.editorial(fontSize:30,color:Colors.white,height:1.15)),
              gap(8),const Text('Город в твоих кадрах. Сохраняй моменты, к которым хочется возвращаться.',style:TextStyle(color:Colors.white70,height:1.4,fontSize:13)),
              gap(14),FilledButton.icon(onPressed:()=>postDialog(c),icon:const Icon(Icons.add_a_photo_outlined,size:18),label:const Text('Новая запись')),
            ])),
            const Positioned(bottom:6,right:8,child:Text('ИИ-иллюстрация',style:TextStyle(color:Colors.white70,fontSize:9))),
          ]))),
        gap(12),Row(children:[
          Expanded(child:panel(c,stat(c,'${posts.length}','Записи'),padding:const EdgeInsets.all(8),radius:16)),
          const SizedBox(width:8),
          Expanded(child:panel(c,stat(c,'${posts.map((p)=>p['place']).toSet().length}','Места'),padding:const EdgeInsets.all(8),radius:16)),
          const SizedBox(width:8),
          Expanded(child:panel(c,stat(c,'${posts.fold<int>(0,(count,p)=>count+GalleryAlbum.photos(p).length)}','Фото'),padding:const EdgeInsets.all(8),radius:16)),
        ]),gap(18),heading(c,'Мои воспоминания'),gap(8),
        TextField(controller:gallerySearch,onChanged:(v)=>setState(()=>galleryQuery=v),decoration:InputDecoration(prefixIcon:const Icon(Icons.search),hintText:'Место, заметка или дата',suffixIcon:galleryQuery.isEmpty?null:IconButton(tooltip:'Очистить поиск',onPressed:(){gallerySearch.clear();setState(()=>galleryQuery='');},icon:const Icon(Icons.close)))),
        gap(8),Row(children:[Expanded(child:FilterChip(label:const Text('Только фото'),selected:galleryPhotosOnly,onSelected:(v)=>setState(()=>galleryPhotosOnly=v))),IconButton(tooltip:galleryNewest?'Сначала старые':'Сначала новые',onPressed:()=>setState(()=>galleryNewest=!galleryNewest),icon:Icon(galleryNewest?Icons.arrow_downward:Icons.arrow_upward)),IconButton(tooltip:'Сетка',onPressed:()=>setState(()=>feedSection=0),icon:Icon(Icons.grid_view,color:feedSection==0?colors(c).primary:null)),IconButton(tooltip:'Список',onPressed:()=>setState(()=>feedSection=1),icon:Icon(Icons.view_agenda_outlined,color:feedSection==1?colors(c).primary:null))]),
      ]))),
      if(entries.isEmpty)SliverFillRemaining(hasScrollBody:false,child:Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
        Icon(Icons.photo_library_outlined,size:64,color:colors(c).primary),gap(),title(posts.isEmpty?'Ваши воспоминания здесь':'Ничего не найдено',size:22),gap(8),muted(c,posts.isEmpty?'Добавьте место, фотографию или заметку после прогулки.':'Попробуйте другой запрос или уберите фильтр.'),gap(),
        if(posts.isEmpty)FilledButton.tonalIcon(onPressed:()=>postDialog(c),icon:const Icon(Icons.add_a_photo_outlined),label:const Text('Первая запись')) else OutlinedButton(onPressed:(){gallerySearch.clear();setState((){galleryQuery='';galleryPhotosOnly=false;});},child:const Text('Сбросить поиск')),
      ])))) else if(feedSection==0)SliverPadding(padding:const EdgeInsets.all(16),sliver:SliverGrid.builder(gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:MediaQuery.sizeOf(c).width<350||MediaQuery.textScalerOf(c).scale(14)>18?1:2,mainAxisSpacing:12,crossAxisSpacing:12,mainAxisExtent:240),itemCount:entries.length,itemBuilder:(ctx,i){
        final p=entries[i];final place=find(p['place'].toString());
        return CityStagger(index:i,child:Card(clipBehavior:Clip.antiAlias,margin:EdgeInsets.zero,child:InkWell(onTap:()=>galleryDetail(c,p),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Expanded(child:Stack(fit:StackFit.expand,children:[galleryImage(c,p),if(GalleryAlbum.photos(p).length>1)Positioned(right:8,top:8,child:pill(c,'${GalleryAlbum.photos(p).length} фото',icon:Icons.collections_outlined,color:colors(c).surface,foreground:colors(c).onSurface))])),
          Padding(padding:const EdgeInsets.all(9),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(place==null?'Алматы':displayName(place),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700)),
            gap(3),muted(c,p['date']?.toString().split('T').first??'',maxLines:1),gap(4),Text(p['body'].toString(),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12,height:1.3)),
          ])),
        ]))));
      })) else SliverPadding(padding:const EdgeInsets.all(16),sliver:SliverList.builder(itemCount:entries.length,itemBuilder:(ctx,i){
        final p=entries[i];final place=find(p['place'].toString());
        return Card(child:ListTile(leading:ClipRRect(borderRadius:BorderRadius.circular(8),child:SizedBox(width:56,height:56,child:galleryImage(c,p,height:56))),title:Text(place==null?'Алматы':displayName(place)),subtitle:Text('${p['date']?.toString().split('T').first??''}\n${p['body']}',maxLines:3,overflow:TextOverflow.ellipsis),onTap:()=>galleryDetail(c,p),trailing:const Icon(Icons.chevron_right)));
      })),
    ]);
  }
  Future<void> addStop(BuildContext c)async{
    final p=await showModalBottomSheet<Place>(context:c,isScrollControlled:true,builder:(ctx)=>SafeArea(child:FractionallySizedBox(heightFactor:.8,child:StatefulBuilder(builder:(ctx,refresh){return _StopPicker(places:places.where((p)=>!stops.contains(p.id)).toList());}))));
    if(p!=null&&mounted)change((){stops.add(p.id);invalidate();});
  }
  void moveStop(int i,int delta){final j=i+delta;if(j<0||j>=stops.length)return;change((){final v=stops.removeAt(i);stops.insert(j,v);invalidate();});}
  GuideConfig readGuideConfig(){
    try{return GuideConfig.fromJson(Map<String,dynamic>.from(jsonDecode(prefs.getString('guide_config')??'{}') as Map));}catch(_){return const GuideConfig();}
  }
  Future<void> openGuide(BuildContext c) async {
    final selection=await Navigator.of(c).push<GuideSelection>(CityDetailRoute<GuideSelection>(reduced:MediaQuery.disableAnimationsOf(c),builder:(_)=>GuideScreen(
      catalog:places.map((p)=>GuideOption(p.id,displayName(p),p.category,p.point,favorite:favorites.contains(p.id),visited:visited.contains(p.id),
        landmark:cityStamps.any((stamp)=>stamp.id==p.id),description:p.description,address:p.address)).toList(),
      origin:gps??center,hasGps:gps!=null,initialInterests:(prefs.getStringList('guide_interests')??[]).toSet(),initialConfig:readGuideConfig(),traveler:name)));
    if(selection==null||!mounted)return;
    if(stops.isNotEmpty&&c.mounted){final ok=await showDialog<bool>(context:c,builder:(ctx)=>AlertDialog(title:const Text('Заменить черновик?'),content:const Text('Сохранённые путеводители останутся.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Заменить'))]));if(ok!=true||!mounted)return;}
    change((){stops=selection.plan.stops.map((p)=>p.id).toList();mode=RouteService.personalMode(selection.mode.name);tripDate=selection.config.tripDate;invalidate();tab=3;});
    try{prefs.save({'guide_interests':selection.interests.toList(),'guide_config':jsonEncode(selection.config.toJson())});}
    catch(_){if(c.mounted)notify(c,'Не удалось сохранить параметры путеводителя');}
  }
  Future<void> pickTripDate(BuildContext c)async{
    final now=DateTime.now();final today=DateTime(now.year,now.month,now.day);
    final last=DateTime(today.year+5,today.month,today.day);
    final saved=DateTime.tryParse(tripDate??'');
    final initial=saved!=null&&!saved.isBefore(today)&&!saved.isAfter(last)?saved:today;
    final date=await showDatePicker(context:c,initialDate:initial,firstDate:today,lastDate:last);
    if(date!=null&&mounted)change(()=>tripDate=GuideConfig.validDate(date.toIso8601String().split('T').first));
  }
  Widget routes(BuildContext c)=>page(c,[heading(c,'Мой путеводитель',trailing:'Очистить',onTap:()=>deleteLocal(c,'черновик маршрута',(){stops.clear();tripDate=null;invalidate();})),gap(8),muted(c,'Составьте пешую прогулку или поездку на автомобиле.'),gap(12),dayHero(c),gap(12),travelTools(c),gap(8),ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.calendar_today_outlined),title:Text(tripDate??'Дата прогулки не выбрана'),onTap:()=>pickTripDate(c),trailing:tripDate==null?const Icon(Icons.chevron_right):IconButton(tooltip:'Убрать дату',onPressed:()=>change(()=>tripDate=null),icon:const Icon(Icons.close))),gap(8),SegmentedButton<RouteMode>(segments:const [ButtonSegment(value:RouteMode.walking,icon:Icon(Icons.directions_walk),label:Text('Пешком')),ButtonSegment(value:RouteMode.driving,icon:Icon(Icons.directions_car),label:Text('Авто'))],selected:{mode},onSelectionChanged:(s)=>change((){mode=s.first;invalidate();})),gap(),ClipRRect(borderRadius:BorderRadius.circular(24),child:SizedBox(height:176,child:Stack(children:[Positioned.fill(child:cityMap(c,preview:true)),Positioned(bottom:8,left:8,child:pill(c,'${routeStops.length} остановок · Алматы',color:colors(c).surface,foreground:colors(c).onSurface)),Positioned(bottom:4,right:4,child:attribution(c))]))),gap(),heading(c,'Остановки маршрута',trailing:'Добавить',onTap:()=>addStop(c)),muted(c,'Меняйте порядок остановок'),gap(12),panel(c,Column(children:[infoRow(c,Icons.my_location,'Моё местоположение',gps==null?'GPS · укажите при построении':'${gps!.latitude.toStringAsFixed(4)}, ${gps!.longitude.toStringAsFixed(4)} · старт'),if(routeStops.isNotEmpty)const Divider(),for(int i=0;i<routeStops.length;i++)... [Row(children:[CircleAvatar(radius:13,backgroundColor:colors(c).primary,foregroundColor:colors(c).onPrimary,child:Text('${i+1}',style:const TextStyle(fontSize:12))),const SizedBox(width:8),placeImage(routeStops[i],height:44,width:44,radius:12),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(displayName(routeStops[i]),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700)),muted(c,routeStops[i].address.isEmpty?routeStops[i].category:routeStops[i].address,maxLines:1)])),SizedBox(width:34,child:Column(children:[IconButton(visualDensity:VisualDensity.compact,onPressed:i==0?null:()=>moveStop(i,-1),icon:const Icon(Icons.arrow_upward,size:18)),IconButton(visualDensity:VisualDensity.compact,onPressed:i==routeStops.length-1?null:()=>moveStop(i,1),icon:const Icon(Icons.arrow_downward,size:18))])),IconButton(visualDensity:VisualDensity.compact,onPressed:()=>change((){stops.remove(routeStops[i].id);invalidate();}),icon:const Icon(Icons.close,size:18))]),if(i!=routeStops.length-1)const Divider()],if(routeStops.isEmpty)...[gap(12),OutlinedButton.icon(onPressed:()=>change((){stops=highlights.map((p)=>p.id).toList();invalidate();}),icon:const Icon(Icons.auto_awesome,size:18),label:const Text('Пример: прогулка по центру'))],gap(8),SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:()=>addStop(c),icon:const Icon(Icons.add_location_alt_outlined),label:const Text('Добавить остановку')))])),gap(),panel(c,Row(children:[Icon(Icons.group_outlined,color:colors(c).primary),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Скопировать маршрут',style:TextStyle(fontWeight:FontWeight.w700)),muted(c,'Скопируйте список остановок')])),TextButton(onPressed:routeStops.isEmpty?null:()async{await Clipboard.setData(ClipboardData(text:routeStops.map((p)=>p.name).join(' → ')));if(c.mounted)notify(c,'Маршрут скопирован');},child:const Text('Поделиться'))])),gap(),gap(24),title('Сохранённые маршруты',size:22),gap(),if(savedRoutes.isEmpty)muted(c,'Пока нет сохранённых маршрутов.'),for(final r in savedRoutes)Padding(padding:const EdgeInsets.only(bottom:8),child:routeCard(c,r))],footer:Row(children:[Expanded(child:FilledButton.icon(onPressed:routing||routeStops.isEmpty?null:()=>buildRoute(c),icon:const Icon(Icons.navigation_outlined),label:Text(routing?'Расчёт…':'Начать маршрут'))),const SizedBox(width:8),roundButton(c,Icons.bookmark_border,routeStops.isEmpty?null:()=>saveRoute(c),tooltip:'Сохранить маршрут')]));
  Widget routeCard(BuildContext c,Map<String,dynamic> r){
    final ids=(r['stops'] as List? ?? []).whereType<String>().toList();
    final savedMode=RouteService.personalMode(r['mode']);
    final date=GuideConfig.validDate(r['tripDate']);
    return panel(c,ListTile(contentPadding:EdgeInsets.zero,leading:Icon(Icons.alt_route,color:colors(c).primary),
      title:Text(r['name'].toString(),style:const TextStyle(fontWeight:FontWeight.w700)),
      subtitle:Text('${ids.length} остановок · ${transportName(savedMode)}${date==null?'':'\n$date'}'),
      onTap:()=>openSavedTrip(r),
      trailing:PopupMenuButton<String>(onSelected:(v){
        if(v=='rename'){saveRoute(c,existing:r);}else if(v=='calendar'){exportTrip(c,r);}else{deleteLocal(c,'маршрут',()=>savedRoutes.remove(r));}
      },itemBuilder:(_)=>[const PopupMenuItem(value:'rename',child:Text('Переименовать')),if(date!=null)const PopupMenuItem(value:'calendar',child:Text('Добавить в календарь')),const PopupMenuItem(value:'delete',child:Text('Удалить'))])));
  }
  Widget journeyProgress(BuildContext c){
    final count=visited.length;
    final thresholds=[0,3,7,12,20,30,45,60,80,100];
    final level=thresholds.lastIndexWhere((v)=>count>=v)+1;
    final next=level==10?100:thresholds[level];
    final current=thresholds[level-1];
    final fraction=level==10?1.0:((count-current)/(next-current)).clamp(0.0,1.0).toDouble();
    final titles=['Новичок','Любопытный','Горожанин','Исследователь','Знаток','Путешественник','Следопыт','Эксперт','Амбассадор','Легенда города'];
    return panel(c,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[CircleAvatar(radius:24,backgroundColor:colors(c).primaryContainer,foregroundColor:colors(c).onPrimaryContainer,child:const Icon(Icons.emoji_events_outlined,size:27)),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[muted(c,'Уровень $level из 10'),title(titles[level-1],size:22)])),Text('$count / $next',style:TextStyle(color:colors(c).primary,fontWeight:FontWeight.w800))]),
      gap(12),ClipRRect(borderRadius:BorderRadius.circular(20),child:TweenAnimationBuilder<double>(tween:Tween<double>(begin:0,end:fraction),duration:MediaQuery.disableAnimationsOf(c)?Duration.zero:const Duration(milliseconds:650),curve:Curves.easeOutCubic,builder:(_,value,__)=>LinearProgressIndicator(value:value,minHeight:9))),gap(8),muted(c,level==10?'Максимальный уровень':'До следующего уровня: ${next-count} мест'),
      gap(14),Wrap(spacing:8,runSpacing:8,children:[
        achievement(c,Icons.flag_outlined,'Первое место',count>=1),
        achievement(c,Icons.park_outlined,'10 мест',count>=10),
        achievement(c,Icons.alt_route,'Первый маршрут',savedRoutes.isNotEmpty),
        achievement(c,Icons.star_outline,'Первый отзыв',reviews.isNotEmpty),
        achievement(c,Icons.camera_alt_outlined,'Фотоотзыв',reviews.any((r)=>r['photo'] is String)),
        achievement(c,Icons.bookmark_border,'5 избранных',favorites.length>=5),
      ]),
    ]),radius:24);
  }
  Widget achievement(BuildContext c,IconData icon,String label,bool unlocked)=>Chip(
    avatar:Icon(unlocked?icon:Icons.lock_outline,size:17,color:unlocked?colors(c).primary:colors(c).onSurfaceVariant),
    label:Text(label),backgroundColor:unlocked?colors(c).primaryContainer:colors(c).surfaceContainerLow,
  );
  Widget visitBreakdown(BuildContext c){
    final visitedPlaces=places.where((p)=>visited.contains(p.id)).toList();
    return panel(c,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      title('Статистика посещений',size:21),gap(10),
      if(visitedPlaces.isEmpty)muted(c,'Отметьте посещённое место, чтобы увидеть статистику.'),
      for(final category in categories.where((v)=>v!='Все'))if(visitedPlaces.any((p)=>p.category==category))...[
        Row(children:[Icon(categoryIcon(category),size:18,color:colors(c).primary),const SizedBox(width:8),Expanded(child:Text(category)),Text('${visitedPlaces.where((p)=>p.category==category).length}')]),gap(5),
        LinearProgressIndicator(value:visitedPlaces.where((p)=>p.category==category).length/visitedPlaces.length,minHeight:6,borderRadius:BorderRadius.circular(8)),gap(10),
      ],
      muted(c,'Отзывы: ${reviews.length} · Избранное: ${favorites.length} · Фотоотзывы: ${reviews.where((r)=>r['photo'] is String).length}'),
    ]),radius:20);
  }
  void openVisitHistory(BuildContext c){final history=visitHistory;Navigator.of(c).push(MaterialPageRoute<void>(builder:(ctx)=>Scaffold(appBar:AppBar(title:const Text('История посещений')),body:ListView.builder(itemCount:history.length,padding:const EdgeInsets.all(16),itemBuilder:(ctx,i){final p=history[i];return ListTile(leading:categoryTile(ctx,p,size:46),title:Text(displayName(p)),subtitle:Text(visitDates[p.id]?.split('T').first??'Дата не сохранена'),trailing:const Icon(Icons.chevron_right),onTap:()=>detail(ctx,p));}))));}
  void openPersonalMap(BuildContext c)=>Navigator.of(c).push(MaterialPageRoute<void>(builder:(ctx)=>Scaffold(appBar:AppBar(title:const Text('Мои посещённые места')),body:personalMap(ctx))));
  Widget profileHeader(BuildContext c){
    final scheme=colors(c);
    final count=visited.length;
    const thresholds=[0,3,7,12,20,30,45,60,80,100];
    const titles=['Новичок','Любопытный','Горожанин','Исследователь','Знаток','Путешественник','Следопыт','Эксперт','Амбассадор','Легенда города'];
    final level=thresholds.lastIndexWhere((v)=>count>=v)+1;
    final next=level==10?100:thresholds[level];
    final fraction=level==10?1.0:((count-thresholds[level-1])/(next-thresholds[level-1])).clamp(0.0,1.0).toDouble();
    final badge=reward(displayedReward('badge'));
    return CityReveal(child:Container(
      padding:const EdgeInsets.all(20),
      decoration:BoxDecoration(
        borderRadius:BorderRadius.circular(28),
        gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
          colors:[Color.lerp(scheme.primary,Colors.black,.45)!,Color.lerp(scheme.primary,Colors.black,.22)!]),
        boxShadow:[BoxShadow(color:scheme.primary.withValues(alpha:.16),blurRadius:20,offset:const Offset(0,8))]),
      child:Column(children:[
        Row(children:[
          const Icon(Icons.explore_outlined,color:Colors.white70,size:20),
          const SizedBox(width:6),const Expanded(child:Text('ПУТЕШЕСТВЕННИК',style:TextStyle(color:Colors.white70,fontSize:10,letterSpacing:1.3,fontWeight:FontWeight.w800))),
          IconButton(onPressed:()=>editName(c),icon:const Icon(Icons.edit_outlined,color:Colors.white),tooltip:'Изменить имя'),
        ]),
        Stack(alignment:Alignment.bottomRight,children:[
          framedAvatar(c,size:92),
          Material(color:Colors.white,shape:const CircleBorder(),child:InkWell(customBorder:const CircleBorder(),
            onTap:()async{final x=await pickPhoto(c);if(mounted&&x!=null)change(()=>photo=x);},
            child:Padding(padding:const EdgeInsets.all(9),child:Icon(Icons.camera_alt_outlined,size:18,color:Color.lerp(scheme.primary,Colors.black,.35))))),
        ]),
        gap(10),pill(c,'Уровень $level',color:const Color(0xffe8bc68),foreground:const Color(0xff3b2800),icon:Icons.workspace_premium_outlined),
        gap(8),Text(name,textAlign:TextAlign.center,style:CityFonts.editorial(fontSize:30,color:Colors.white,height:1.15)),
        gap(5),Text('${titles[level-1]} · Алматы',style:const TextStyle(color:Colors.white70,fontSize:13)),
        if(badge!=null)...[gap(8),pill(c,badge.name,color:Colors.white24,foreground:Colors.white,icon:switch(badge.id){'photographer'=>Icons.camera_alt_outlined,'wanderer'=>Icons.hiking,'legend'=>Icons.emoji_events_rounded,_=>Icons.explore_rounded})],
        gap(20),Row(children:[Expanded(child:Text(level==10?'Максимальный уровень':'До следующего уровня: ${next-count} мест',style:const TextStyle(color:Colors.white70,fontSize:12))),Text('$count / $next',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700,fontSize:12))]),
        gap(8),TweenAnimationBuilder<double>(tween:Tween(begin:0,end:fraction),duration:cityDuration(c,600),curve:Curves.easeOutCubic,
          builder:(_,v,__)=>LinearProgressIndicator(value:v,minHeight:7,borderRadius:BorderRadius.circular(12),backgroundColor:Colors.white24,color:const Color(0xffe8bc68))),
      ])));
  }
  Widget profileStats(BuildContext c)=>Row(children:[
    Expanded(child:InkWell(onTap:()=>openVisitHistory(c),borderRadius:BorderRadius.circular(16),child:panel(c,stat(c,'${visited.length}','Места'),radius:16,padding:const EdgeInsets.all(8)))),
    const SizedBox(width:8),
    Expanded(child:InkWell(onTap:()=>setState(()=>profileSection=2),borderRadius:BorderRadius.circular(16),child:panel(c,stat(c,'${savedRoutes.length}','Маршруты'),radius:16,padding:const EdgeInsets.all(8)))),
    const SizedBox(width:8),
    Expanded(child:InkWell(onTap:()=>setState(()=>tab=2),borderRadius:BorderRadius.circular(16),child:panel(c,stat(c,'${posts.length}','Записи'),radius:16,padding:const EdgeInsets.all(8)))),
  ]);
  Widget profile(BuildContext c)=>page(c,[profileHeader(c),gap(12),profileStats(c),gap(12),discoveryRewards(c),gap(18),walletCard(c),gap(12),journeyProgress(c),gap(12),collectionShortcut(c),gap(12),travelTools(c),gap(12),monthlyChallenge(c),gap(16),visitBreakdown(c),gap(24),heading(c,'Личная карта города',trailing:'Открыть',onTap:()=>openPersonalMap(c)),gap(8),InkWell(onTap:()=>openPersonalMap(c),child:ClipRRect(borderRadius:BorderRadius.circular(24),child:SizedBox(height:144,child:Stack(children:[Positioned.fill(child:IgnorePointer(child:personalMap(c))),Positioned(bottom:12,left:12,child:pill(c,'Открыто ${visited.length} локаций',color:colors(c).surface,foreground:colors(c).onSurface))])))),gap(20),horizontalChips([for(int i=0;i<4;i++)CityChip(label:['Фотодневник','Избранное','Маршруты','Отзывы'][i],selected:profileSection==i,onTap:()=>setState(()=>profileSection=i))]),gap(10),if(profileSection==0)...[panel(c,Column(children:[ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.photo_library_outlined),title:const Text('Моя галерея'),subtitle:Text('${posts.length} личных записей'),trailing:const Icon(Icons.chevron_right),onTap:()=>setState(()=>tab=2)),if(posts.isNotEmpty)SizedBox(height:100,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:min(posts.length,6),separatorBuilder:(_,__)=>const SizedBox(width:8),itemBuilder:(ctx,i)=>InkWell(onTap:()=>galleryDetail(c,posts[i]),child:ClipRRect(borderRadius:BorderRadius.circular(12),child:SizedBox(width:100,child:galleryImage(c,posts[i],height:100))))))])),TextButton.icon(onPressed:()=>postDialog(c),icon:const Icon(Icons.add_a_photo_outlined),label:const Text('Добавить запись'))],if(profileSection==1)...[if(favorites.isEmpty)muted(c,'Добавляйте места в избранное.'),for(final p in places.where((p)=>favorites.contains(p.id)))Padding(padding:const EdgeInsets.only(bottom:8),child:placeCard(c,p))],if(profileSection==2)...[if(savedRoutes.isEmpty)muted(c,'Пока нет сохранённых маршрутов.'),for(final r in savedRoutes)Padding(padding:const EdgeInsets.only(bottom:8),child:routeCard(c,r))],if(profileSection==3)...[if(reviews.isEmpty)muted(c,'Вы пока не оставили отзывов.'),for(final r in reviews)Padding(padding:const EdgeInsets.only(bottom:10),child:personalReviewCard(c,r,showPlace:true))],gap(20),title('История посещений',size:22),gap(),if(visited.isEmpty)muted(c,'Отмечайте посещения на страницах мест.'),for(final p in visitHistory.take(10))Padding(padding:const EdgeInsets.only(bottom:8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[muted(c,visitDates[p.id]?.split('T').first??'Дата не сохранена'),placeCard(c,p)])),if(visitHistory.length>10)TextButton(onPressed:()=>openVisitHistory(c),child:const Text('Вся история посещений')),gap(),panel(c,ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.interests_outlined),title:const Text('Мои интересы'),subtitle:const Text('Настроить рекомендации'),trailing:const Icon(Icons.chevron_right),onTap:()=>editInterests(c))),gap(8),panel(c,ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.backup_outlined),title:const Text('Резервные копии'),subtitle:const Text('Сохранить и восстановить личные данные'),trailing:const Icon(Icons.chevron_right),onTap:()=>openBackups(c))),gap(8),panel(c,SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Тёмная тема'),value:dark,onChanged:(v)=>change(()=>dark=v))),TextButton(onPressed:()=>launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')),child:const Text('© OpenStreetMap contributors'))],controller:profileScroll);
  Widget personalMap(BuildContext c){final points=places.where((p)=>visited.contains(p.id)).toList();return Stack(children:[Positioned.fill(child:FlutterMap(key:ValueKey('personal-${visited.join(',')}'),options:MapOptions(initialCenter:points.isEmpty?center:points.first.point,initialZoom:12,initialCameraFit:points.length>1?CameraFit.coordinates(coordinates:points.map((p)=>p.point).toList(),padding:const EdgeInsets.all(25),maxZoom:15):null),children:[ColorFiltered(colorFilter:ColorFilter.matrix(dark?darkMapMatrix:lightMapMatrix),child:TileLayer(urlTemplate:'https://tile.openstreetmap.org/{z}/{x}/{y}.png',userAgentPackageName:'kz.cityway.cityway')),MarkerLayer(markers:[for(final p in points)Marker(point:p.point,width:24,height:24,child:CircleAvatar(backgroundColor:colors(c).primary,child:Icon(Icons.check,size:15,color:colors(c).onPrimary)))])])),Positioned(right:5,bottom:3,child:attribution(c))]);}
  Widget stat(BuildContext c,String n,String label)=>Column(children:[CityCount(value:int.tryParse(n)??0,style:CityFonts.mono(fontSize:24,fontWeight:FontWeight.w600,color:colors(c).primary)),muted(c,label)]);
}

class _StopPicker extends StatefulWidget{
  const _StopPicker({required this.places,this.heading='Выбрать место'});final List<Place> places;final String heading;
  @override State<_StopPicker> createState()=>_StopPickerState();
}
class _StopPickerState extends State<_StopPicker>{
  String query='';
  @override Widget build(BuildContext context){final list=widget.places.where((p)=>SearchWords.matches(p.searchText,query)).toList();return Column(children:[const SizedBox(height:12),Text(widget.heading,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w700)),Padding(padding:const EdgeInsets.all(16),child:TextField(onChanged:(v)=>setState(()=>query=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Название или адрес'))),Expanded(child:ListView.builder(itemCount:list.length,itemBuilder:(ctx,i){final p=list[i];return ListTile(leading:Icon(categoryIcon(p.category)),title:Text(p.name),subtitle:Text(p.address.isEmpty?p.category:p.address),onTap:()=>Navigator.pop(context,p));}))]);}
}
