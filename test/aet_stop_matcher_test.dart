import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/aet_catalog.dart';
import 'package:cityway/aet_stop_matcher.dart';
import 'package:cityway/transit_service.dart';

Map<String,dynamic> stop(int id,String name,double lon)=>{'type':'node','id':id,'lat':43.25,'lon':lon,'tags':{'highway':'bus_stop','name':name}};
String raw(List<Map<String,dynamic>> elements)=>jsonEncode({'elements':elements});
void main(){
  test('carrier order builds a new directed section from actual OSM stops',(){
    final data=raw([stop(1,'Парк',76.90),stop(2,'ул. Музей',76.91),stop(3,'Вокзал',76.92)]);
    const official=[AetDirection('bus','32','Вокзал',['Парк','Музей','Вокзал'])];
    final matched=AetStopMatcher.match(routeRaw:null,stopRaw:data,official:official);
    expect(matched.single.stops.map((s)=>s.name),['Парк','Музей','Вокзал']);
    final lines=TransitService.mergeAetSegments([],matched);
    expect(lines.single.ref,'32');
    expect(lines.single.partial,isTrue);
    expect(lines.single.stops.every((s)=>s.fromAet),isTrue);
    final ride=TransitService.buildFromLines(lines.single.stops.first.point,[lines.single.stops.last.point],lines);
    expect(ride.stages.any((s)=>s.ride?.ref=='32'),isTrue);
  });
  test('missing or ambiguous stop never creates a connection',(){
    final data=raw([stop(1,'Парк',76.90),stop(2,'Вокзал',76.92),stop(3,'Музей',76.91),stop(4,'Музей',76.914)]);
    const official=[AetDirection('bus','32','Вокзал',['Парк','Музей','Вокзал'])];
    expect(AetStopMatcher.match(routeRaw:null,stopRaw:data,official:official),isEmpty);
  });
  test('same route membership disambiguates duplicate names',(){
    final data=raw([stop(1,'Парк',76.90),stop(2,'Вокзал',76.91),stop(3,'Парк',77.0),
      {'type':'relation','id':100,'tags':{'route':'bus','ref':'32'},'members':[{'type':'node','ref':1,'role':'stop'},{'type':'node','ref':2,'role':'stop'}]}]);
    const official=[AetDirection('bus','32','Вокзал',['Парк','Вокзал'])];
    final matched=AetStopMatcher.match(routeRaw:data,official:official);
    expect(matched.single.stops.first.point.longitude,76.90);
  });
  test('Russian genitive and semicolon aliases match carrier names',(){
    final data=raw([stop(1,'Крылова',76.90),stop(2,'Гончарова;Гончаров',76.91)]);
    const official=[AetDirection('bus','50','Гончаров',['Крылов к-сі','Гончаров к-сі'])];
    final matched=AetStopMatcher.match(routeRaw:null,stopRaw:data,official:official);
    expect(matched.single.stops.map((s)=>s.name),['Крылов к-сі','Гончаров к-сі']);
  });
  test('two nearby anchors resolve a distant duplicate stop name',(){
    final data=raw([stop(1,'Парк',76.90),stop(2,'Музей',76.91),stop(3,'Музей',77.0),stop(4,'Вокзал',76.92)]);
    const official=[AetDirection('bus','50','Вокзал',['Парк','Музей','Вокзал'])];
    final matched=AetStopMatcher.match(routeRaw:null,stopRaw:data,official:official);
    expect(matched.single.stops[1].point.longitude,76.91);
  });
  test('up to two missing coordinates retain carrier ordering without inventing stops',(){
    final data=raw([stop(1,'Парк',76.90),stop(2,'Вокзал',76.92)]);
    const official=[AetDirection('bus','50','Вокзал',['Парк','Неизвестная А','Неизвестная Б','Вокзал'])];
    final result=AetStopMatcher.match(routeRaw:null,stopRaw:data,official:official);
    expect(result.single.stops.map((s)=>s.name),['Парк','Вокзал']);
  });
  test('long unlocated runs remain disconnected',(){
    final data=raw([stop(1,'Парк',76.90),stop(2,'Вокзал',76.92)]);
    const official=[AetDirection('bus','50','Вокзал',['Парк','Неизвестная А','Неизвестная Б','Неизвестная В','Вокзал'])];
    expect(AetStopMatcher.match(routeRaw:null,stopRaw:data,official:official),isEmpty);
  });
  test('intersection component is matched only near a known neighbor',(){
    final data=raw([stop(1,'Крылова',76.90),stop(2,'Розыбакиева',76.905),stop(3,'Розыбакиева',77.0)]);
    const official=[AetDirection('bus','50','Райымбек',['Крылов к-сі','Райымбек/Розыбакиев'])];
    final result=AetStopMatcher.match(routeRaw:null,stopRaw:data,official:official);
    expect(result.single.stops.last.point.longitude,76.905);
  });
  test('intersection remains unresolved when nearby sites disagree',(){
    final data=raw([stop(1,'Крылова',76.90),stop(2,'Розыбакиева',76.905),stop(3,'Розыбакиева',76.908)]);
    const official=[AetDirection('bus','50','Райымбек',['Крылов к-сі','Райымбек/Розыбакиев'])];
    expect(AetStopMatcher.match(routeRaw:null,stopRaw:data,official:official),isEmpty);
  });
  test('Almaty real stop fixture restores route 50 eastbound on Raiymbek',(){
    // Public OSM stop coordinates from the December 2026 debug snapshot.
    Map<String,dynamic> p(int id,String name,double lat,double lon)=>
      {'type':'node','id':id,'lat':lat,'lon':lon,'tags':{'name':name,'highway':'bus_stop','public_transport':'platform'}};
    final data=raw([
      p(8435195118,'Крылова',43.260397,76.8899252),
      p(8435195119,'Крылова',43.2601548,76.8908967),
      p(12484004324,'Гончарова',43.2624916,76.8950667),
      p(8435195120,'Гончарова',43.2621563,76.8964171),
      p(4441574689,'ТРК Максима',43.2645318,76.9027115),
      p(8435195122,'Рынок Саудакент',43.2649141,76.9050862),
      p(8435195123,'КазНИВИ',43.268154,76.9187737),
      p(3111325697,'Төретай',43.2690128,76.9235223),
    ]);
    const official=[AetDirection('bus','50','Айша Бибі',[
      'Крылов к-сі','Гончаров к-сі','Махима с.о. сауық кешені','Саудакент базары',
      'Теміржол көпірі','ҚазВетҒЗИ','Төретай к-сі',
    ])];
    final matched=AetStopMatcher.match(routeRaw:null,stopRaw:data,official:official);
    expect(matched.single.stops.length,6);
    final line=TransitService.mergeAetSegments([],matched).single;
    final trip=TransitService.buildFromLines(line.stops.first.point,[line.stops.last.point],[line]);
    final ride=trip.stages.firstWhere((s)=>s.ride!=null).ride!;
    expect(ride.ref,'50');
    expect(ride.stops.first.name,'Крылов к-сі');
    expect(ride.stops.last.name,'Төретай к-сі');
    expect(trip.km,lessThan(3.1));
    expect(trip.seconds/60,lessThan(20));
  });
  test('opposite official directions retain their own stop order',(){
    final data=raw([stop(1,'Парк',76.90),stop(2,'Вокзал',76.91)]);
    const official=[AetDirection('bus','32','Вокзал',['Парк','Вокзал']),AetDirection('bus','32','Парк',['Вокзал','Парк'])];
    final matched=AetStopMatcher.match(routeRaw:data,official:official);
    expect(matched.map((d)=>d.stops.first.name),['Парк','Вокзал']);
  });
}
