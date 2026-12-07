import 'dart:convert';
import 'dart:io';
import '../lib/catalog_service.dart';
import '../lib/osm_catalog.dart';
import '../lib/catalog.dart';

String dartJson(Object value)=>const JsonEncoder.withIndent('  ').convert(value).replaceAll(r'$',r'\$');

Future<void> main(List<String> args)async{
  final generated=File('lib/osm_catalog.dart');
  if(!generated.existsSync()||!File('pubspec.yaml').existsSync()){
    stderr.writeln('Run from the CityWay project root.');exitCode=1;return;
  }
  try{
    final fromFile=args.length==2&&args.first=='--file';
    if(args.isNotEmpty&&!fromFile)throw ArgumentError('Usage: dart run tool/preload_catalog.dart [--file path]');
    stdout.writeln(fromFile?'Importing a local OpenStreetMap extract...':'Downloading named places from OpenStreetMap...');
    final result=fromFile?CatalogResult(CatalogService.parse(await File(args[1]).readAsString()),0):await CatalogService.download();
    if(result.places.isEmpty)throw StateError('No new source records; original catalog preserved.');
    final merged=<String,Map<String,dynamic>>{
      for(final item in preloadedOsmCatalog)item['id'] as String:item,
    };
    final maxOsm=CatalogService.limit-(initialCatalog.length-preloadedOsmCatalog.length);
    for(final item in result.places){
      final id=item['id'] as String;
      if(merged.containsKey(id)||merged.length<maxOsm)merged[id]=item;
    }
    final items=merged.values.toList()..sort((a,b)=>(a['name'] as String).compareTo(b['name'] as String));
    final backup=File('${generated.path}.preload.bak');
    generated.copySync(backup.path);
    final tmp=File('${generated.path}.tmp');
    tmp.writeAsStringSync('// OpenStreetMap contributors. ODbL 1.0. https://www.openstreetmap.org/copyright\n// Imported ${DateTime.now().toUtc().toIso8601String()}\nconst preloadedOsmCatalog = <Map<String, dynamic>>${dartJson(items)};\n',flush:true);
    tmp.renameSync(generated.path);
    stdout.writeln('Bundled places: ${items.length}; ${fromFile?'PBF extract':'completed regions: ${result.completed}/${CatalogService.tileCount}'}. Existing IDs preserved.');
  }catch(e){stderr.writeln('Import failed: $e');exitCode=1;}
}
