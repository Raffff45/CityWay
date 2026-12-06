import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

String dartJson(Object value) => const JsonEncoder.withIndent('  ').convert(value).replaceAll(r'$', r'\$');

Future<void> main() async {
  final catalog = File('lib/catalog.dart');
  final main = File('lib/main.dart');
  if (!catalog.existsSync() || !main.existsSync()) {
    stderr.writeln('Run from the CityWay project root.');
    exitCode = 1;
    return;
  }
  const query = r'''[out:json][timeout:35];
(
  nwr["amenity"~"^(restaurant|cafe|fast_food|theatre|cinema)$"]["name"](43.19,76.85,43.30,77.02);
  nwr["leisure"="park"]["name"](43.19,76.85,43.30,77.02);
  nwr["tourism"="museum"]["name"](43.19,76.85,43.30,77.02);
  nwr["shop"="supermarket"]["name"](43.19,76.85,43.30,77.02);
);
out center 400;''';
  try {
    final catText = catalog.readAsStringSync();
    final mainText = main.readAsStringSync();
    const declaration = 'const initialCatalog = <Map<String, dynamic>>[';
    const spread = '...preloadedOsmCatalog,';
    const oldMerge = "places=[...initialCatalog.map(Place.new),...readMaps('osm').map(Place.new)];";
    // A normal typed map literal avoids duplicate IDs across cached and bundled data.
    const merge = "places=<String,Place>{for(final p in readMaps('osm').map(Place.new)) p.id:p,for(final p in initialCatalog.map(Place.new)) p.id:p}.values.toList();";
    // Replace only the cache filter, not other source-link checks.
    const oldPersist = "places.where((p)=>p.id.startsWith('osm/'))";
    const newPersist = "places.where((p)=>p.id.startsWith('osm/')&&!initialCatalog.any((x)=>x['id']==p.id))";
    if (!catText.contains(declaration) || (!mainText.contains(oldMerge) && !mainText.contains(merge)) || (!mainText.contains(oldPersist) && !mainText.contains(newPersist))) {
      throw StateError('Project source differs from the supplied CityWay version. No files changed.');
    }
    stdout.writeln('Downloading OpenStreetMap places...');
    final response = await http.post(Uri.parse('https://overpass-api.de/api/interpreter'), headers: {'User-Agent':'CityWay educational catalog importer/0.1'}, body: {'data':query}).timeout(const Duration(seconds:65));
    if (response.statusCode != 200) throw HttpException('HTTP ${response.statusCode}');
    final root = jsonDecode(response.body) as Map;
    if (root['remark'] != null) throw StateError(root['remark'].toString());
    final items = <Map<String,dynamic>>[];
    final ids = <String>{};
    for (final e in root['elements'] as List) {
      final t = e['tags'] as Map? ?? {};
      final name = t['name'];
      final lat = e['lat'] ?? e['center']?['lat'];
      final lon = e['lon'] ?? e['center']?['lon'];
      final id = 'osm/${e['type']}/${e['id']}';
      if (name is! String || name.trim().isEmpty || lat is! num || lon is! num || !ids.add(id)) continue;
      final category = switch(t['amenity']) {
        'restaurant' || 'fast_food' => 'Рестораны',
        'cafe' => 'Кофе',
        'theatre' || 'cinema' => 'Культура',
        _ => t['leisure']=='park'?'Парки':t['tourism']=='museum'?'Культура':t['shop']!=null?'Магазины':'Места',
      };
      items.add({'id':id,'name':name,'lat':lat,'lon':lon,'category':category,'address':[t['addr:street'],t['addr:housenumber']].whereType<String>().join(' '),'hours':t['opening_hours']??'','cuisine':t['cuisine']??'','description':'Данные OpenStreetMap; сведения могут быть неполными.'});
    }
    if (items.isEmpty) throw StateError('Empty response. Existing catalog preserved.');
    items.sort((a,b)=>(a['name'] as String).compareTo(b['name'] as String));
    final generated = File('lib/osm_catalog.dart');
    final header = '// OpenStreetMap contributors. ODbL 1.0. https://www.openstreetmap.org/copyright\n// Imported ${DateTime.now().toUtc().toIso8601String()}\n';
    var updatedCat = catText;
    if (!updatedCat.contains(spread)) {
      updatedCat = "import 'osm_catalog.dart';\n\n${updatedCat.replaceFirst(declaration, '$declaration\n  $spread')}";
    }
    final updatedMain = mainText.replaceFirst(oldMerge,merge).replaceFirst(oldPersist,newPersist);
    for (final file in [catalog, main, generated]) {
      final backup = File('${file.path}.preload.bak');
      if (file.existsSync() && !backup.existsSync()) file.copySync(backup.path);
    }
    generated.writeAsStringSync('${header}const preloadedOsmCatalog = <Map<String, dynamic>>${dartJson(items)};\n');
    catalog.writeAsStringSync(updatedCat);
    main.writeAsStringSync(updatedMain);
    stdout.writeln('Done. Bundled OSM places: ${items.length}. Original catalog preserved.');
  } catch (e) {
    stderr.writeln('Import failed: $e');
    exitCode = 1;
  }
}
