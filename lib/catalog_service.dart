import 'dart:convert';
import 'package:http/http.dart' as http;

class CatalogResult{
  final List<Map<String,dynamic>> places;
  final int completed;
  const CatalogResult(this.places,this.completed);
}
class CatalogService{
  static const _endpoints=['https://overpass-api.de/api/interpreter','https://overpass.private.coffee/api/interpreter'];
  static const limit=10000;
  // Central Almaty first, then outer districts and adjacent urban areas.
  static const _tiles=[
    '43.15,76.78,43.255,76.94','43.15,76.94,43.255,77.10',
    '43.255,76.78,43.36,76.94','43.255,76.94,43.36,77.10',
    '43.15,76.62,43.255,76.78','43.255,76.62,43.36,76.78',
    '43.36,76.62,43.46,76.78','43.36,76.78,43.46,76.94','43.36,76.94,43.46,77.10',
    '43.15,77.10,43.255,77.22','43.255,77.10,43.36,77.22',
    '43.05,76.78,43.15,76.94','43.05,76.94,43.15,77.10',
  ];
  static int get tileCount=>_tiles.length;
  static String query(String bbox)=>r'''
[out:json][timeout:35];
(
 nwr["amenity"~"^(restaurant|cafe|fast_food|food_court|ice_cream|theatre|cinema|library|arts_centre|marketplace|community_centre|bank|pharmacy|clinic|hospital|university|college|school|place_of_worship|post_office|fuel|charging_station|social_centre)$"]["name"](@BBOX@);
 nwr["leisure"~"^(park|garden|sports_centre|fitness_centre|swimming_pool|playground|stadium|pitch|recreation_ground|nature_reserve|water_park)$"]["name"](@BBOX@);
 nwr["tourism"~"^(museum|gallery|attraction|viewpoint|zoo|theme_park|hotel|guest_house|hostel|artwork|information)$"]["name"](@BBOX@);
 nwr["shop"]["name"](@BBOX@);
 nwr["historic"]["name"](@BBOX@);
 nwr["craft"]["name"](@BBOX@);
);
out center;'''.replaceAll('@BBOX@',bbox);
  static List<Map<String,dynamic>> parse(String raw){
    final root=jsonDecode(raw) as Map;
    if(root['remark']!=null||root['elements'] is! List)throw const FormatException('Неполный ответ OSM');
    final result=<String,Map<String,dynamic>>{};
    for(final e in (root['elements'] as List).whereType<Map>()){
      final t=e['tags'] as Map? ?? {};
      final n=t['name:ru']??t['name'];
      final lat=e['lat']??e['center']?['lat'],lon=e['lon']??e['center']?['lon'];
      if(n is! String||n.trim().isEmpty||lat is! num||lon is! num||!lat.isFinite||!lon.isFinite||lat.abs()>90||lon.abs()>180||e['id']==null||!['node','way','relation'].contains(e['type']))continue;
      final id='osm/${e['type']}/${e['id']}';
      final category=switch(t['amenity']){
        'restaurant'||'fast_food'||'food_court'=>'Рестораны','cafe'||'ice_cream'=>'Кофе','theatre'||'cinema'||'library'||'arts_centre'||'community_centre'=>'Культура','marketplace'=>'Магазины',
        _=>switch(t['leisure']){
          'park'||'garden'||'nature_reserve'||'recreation_ground'=>'Парки','sports_centre'||'fitness_centre'||'swimming_pool'||'playground'||'stadium'||'pitch'||'water_park'=>'Отдых',
          _=>switch(t['tourism']){
            'museum'||'gallery'=>'Культура','zoo'||'theme_park'=>'Отдых',
            _=>t['shop']!=null?'Магазины':t['historic']!=null?'Культура':'Места',
          },
        },
      };
      result[id]={'id':id,'name':n.trim(),'lat':lat,'lon':lon,'category':category,
        'address':[t['addr:street'],t['addr:housenumber']].whereType<String>().join(' '),
        'hours':t['opening_hours']?.toString()??'','cuisine':t['cuisine']?.toString()??'',
        'description':'Данные OpenStreetMap; сведения могут быть неполными.'};
    }
    return result.values.toList();
  }
  static Future<CatalogResult> download({void Function(int,int)? onProgress})async{
    final client=http.Client();
    final items=<String,Map<String,dynamic>>{};
    var completed=0;
    try{
      var processed=0;
      for(final tile in _tiles){
        for(final endpoint in _endpoints){
          try{
            final r=await client.post(Uri.parse(endpoint),headers:{'User-Agent':'CityWay educational city guide','Accept':'application/json'},body:{'data':query(tile)}).timeout(const Duration(seconds:50));
            if(r.statusCode!=200)throw Exception('HTTP ${r.statusCode}');
            final places=parse(utf8.decode(r.bodyBytes));
            for(final p in places){items[p['id'] as String]=p;}
            completed++;break;
          }catch(_){if(endpoint!=_endpoints.last)await Future<void>.delayed(const Duration(seconds:3));}
        }
        processed++;onProgress?.call(processed,_tiles.length);
        if(items.length>=limit)break;
        if(tile!=_tiles.last)await Future<void>.delayed(const Duration(seconds:2));
      }
    }finally{client.close();}
    if(completed==0)throw const FormatException('Все секторы каталога недоступны');
    return CatalogResult(items.values.toList(),completed);
  }
}
