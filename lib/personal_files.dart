import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'local_store.dart';
import 'guide_service.dart';
import 'gallery_album.dart';
import 'place_collections.dart';
import 'travel_tools.dart';

class PersonalFiles{
  static Future<Directory> _directory(String name)async{
    final root=await getApplicationDocumentsDirectory();
    final dir=Directory('${root.path}${Platform.pathSeparator}CityWay${Platform.pathSeparator}$name');
    await dir.create(recursive:true);return dir;
  }
  static Future<String> writeCalendar(String data)async{
    final dir=await _directory('calendar');
    final file=File('${dir.path}${Platform.pathSeparator}walk-${DateTime.now().microsecondsSinceEpoch}.ics');
    await file.writeAsString(data,flush:true);
    return file.path;
  }
  static Future<File> backup(LocalStore store)async{
    final dir=await _directory('backups');
    final file=File('${dir.path}${Platform.pathSeparator}cityway-${DateTime.now().microsecondsSinceEpoch}.json');
    final temp=File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode({'format':'cityway-backup-v1','created':DateTime.now().toIso8601String(),'data':store.snapshot()}),flush:true);
    return temp.rename(file.path);
  }
  static Future<List<File>> listBackups()async{
    final dir=await _directory('backups');
    final files=await dir.list(followLinks:false).where((v)=>v is File&&v.path.endsWith('.json')).cast<File>().toList();
    files.sort((a,b)=>b.path.compareTo(a.path));return files;
  }
  static Map<String,Object?> decodeBackup(String raw){
    final root=jsonDecode(raw);
    if(root is! Map||root['format']!='cityway-backup-v1'||root['data'] is! Map)throw const FormatException('Неизвестный формат копии');
    final data=Map<String,Object?>.from(root['data'] as Map);
    // Backward compatible with backups made before personal collections.
    data.putIfAbsent('place_collections',()=>null);
    data.putIfAbsent('recent_places',()=> <String>[]);
    data.putIfAbsent('travel_expenses',()=>null);
    data.putIfAbsent('travel_budget',()=>null);
    data.putIfAbsent('city_wallet',()=>null);
    final wallet=data['city_wallet'];
    if(wallet!=null&&(wallet is! String||wallet.length>3000000||jsonDecode(wallet) is! Map))throw const FormatException('Некорректный кошелёк');
    if(!LocalStore.backupKeys.every(data.containsKey))throw const FormatException('Неполная копия');
    for(final k in ['name','avatar','mode','guide_config','trip_date','visit_dates']){
      if(data[k]!=null&&data[k] is! String)throw const FormatException('Некорректная настройка');
    }
    for(final k in ['dark','onboarded']){
      if(data[k]!=null&&data[k] is! bool)throw const FormatException('Некорректная настройка');
    }
    for(final k in ['favorites','visited','stops','guide_interests']){
      final v=data[k];if(v is! List||v.any((x)=>x is! String))throw const FormatException('Некорректный список мест');
    }
    for(final k in ['posts','reviews','savedRoutes','osm']){
      final rawList=data[k];
      if(rawList is! String)throw const FormatException('Некорректная коллекция');
      final list=jsonDecode(rawList);
      if(list is! List||list.any((v)=>v is! Map))throw const FormatException('Некорректная коллекция');
      for(final v in list.cast<Map>()){
        if(k=='posts'&&(v['place'] is! String||v['body'] is! String||v['author'] is! String))throw const FormatException('Некорректная запись дневника');
        if(k=='reviews'&&(v['place'] is! String||v['body'] is! String||v['rating'] is! num||(v['rating'] as num)<1||(v['rating'] as num)>5))throw const FormatException('Некорректный отзыв');
        if(k=='savedRoutes'&&(v['name'] is! String||v['stops'] is! List||(v['stops'] as List).any((x)=>x is! String)))throw const FormatException('Некорректный маршрут');
        if(k=='osm'&&(v['id'] is! String||v['name'] is! String||v['category'] is! String||v['lat'] is! num||v['lon'] is! num||!((v['lat'] as num).isFinite)||!((v['lon'] as num).isFinite)||(v['lat'] as num).abs()>90||(v['lon'] as num).abs()>180))throw const FormatException('Некорректное место');
        if(k=='posts'||k=='reviews')_validatePhoto(v['photo']);
        if(k=='posts'&&v.containsKey('photos')){
          final photos=v['photos'];
          if(photos is! List||photos.length>GalleryAlbum.maxPhotos||photos.any((p)=>p is! String||p.isEmpty))throw const FormatException('Некорректный фотоальбом');
          for(final photo in photos){_validatePhoto(photo);}
        }
      }
    }
    PlaceCollection.validate(data['place_collections']);
    TravelExpense.validate(data['travel_expenses']);
    final budget=data['travel_budget'];
    if(budget!=null&&(budget is! String||int.tryParse(budget)==null||int.parse(budget)<0||int.parse(budget)>100000000))throw const FormatException('Некорректный бюджет');
    if(data['recent_places'] is! List||(data['recent_places'] as List).any((v)=>v is! String))throw const FormatException('Некорректная история просмотра');
    _validatePhoto(data['avatar']);
    if(data['trip_date']!=null&&GuideConfig.validDate(data['trip_date'])==null)throw const FormatException('Некорректная дата');
    return {for(final key in LocalStore.backupKeys)key:data[key]};
  }
  static void _validatePhoto(Object? photo){
    if(photo==null)return;
    if(photo is! String||photo.length>2000000)throw const FormatException('Некорректное фото');
    base64Decode(photo);
  }
  static Future<void> restore(LocalStore store,File file)async{
    if(await file.length()>200*1024*1024)throw const FormatException('Копия слишком большая');
    final data=decodeBackup(await file.readAsString());
    await backup(store); // Preserve the current profile before replacing it.
    store.restoreSnapshot(data);
  }
}
