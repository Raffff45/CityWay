import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:cityway/transit_service.dart';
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
  test('station directory includes Kalkaman',(){
    expect(TransitService.metroStations.length,12);
    expect(TransitService.metroStations.last,'Калкаман');
  });
}
