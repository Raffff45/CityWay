import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:cityway/transit_service.dart';
import 'package:cityway/route_service.dart';
void main(){
  const a=LatLng(43.25,76.90),b=LatLng(43.25,76.92),c=LatLng(43.25,76.94);
  test('metro and trolleybus transfer',(){
    const lines=[
      BusLine('A','Metro',[BusStop('A',a),BusStop('B',b)],kind:TransitKind.metro),
      BusLine('1','Trolley',[BusStop('B',b),BusStop('C',c)],kind:TransitKind.trolleybus),
    ];
    final route=TransitService.buildFromLines(a,[c],lines);
    expect(route.instructions.any((v)=>v.contains('Метро')),isTrue);
    expect(route.instructions.any((v)=>v.contains('Троллейбус')),isTrue);
    expect(route.schematic,isTrue);
  });
  test('direction cannot be reversed',(){
    const lines=[BusLine('1','Bus',[BusStop('A',a),BusStop('B',b)])];
    expect(()=>TransitService.buildFromLines(b,[a],lines),throwsException);
  });
  test('journey stages and only forward alternatives with matching stops',(){
    const start=LatLng(43.25,76.899),end=LatLng(43.25,76.941);
    const lines=[
      BusLine('120','First',[BusStop('Скрябина',a),BusStop('Промежуточная',b),BusStop('Алтынсарина',c)]),
      BusLine('4','Second',[BusStop('Скрябина',a),BusStop('Алтынсарина',c)]),
      BusLine('6','Reverse',[BusStop('Алтынсарина',c),BusStop('Скрябина',a)]),
    ];
    final route=TransitService.buildFromLines(start,[end],lines,destinationNames:['Музей']);
    final ride=route.stages.where((s)=>s.kind==JourneyKind.bus).single;
    expect(ride.from,'Скрябина');
    expect(ride.to,'Алтынсарина');
    expect({ride.ride!.ref,...ride.alternatives.map((o)=>o.ref)},{'120','4'});
    expect(ride.ride!.stops.first.name,'Скрябина');
    expect(ride.alternatives.single.stops.last.name,'Алтынсарина');
    expect(route.stages.first.kind,JourneyKind.walk);
    expect(route.stages.last.kind,JourneyKind.arrival);
    expect(route.stages.last.to,'Музей');
  });
  test('station directory includes Kalkaman',(){
    expect(TransitService.metroStations.length,12);
    expect(TransitService.metroStations.last,'Калкаман');
  });
}
