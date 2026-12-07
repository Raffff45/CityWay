import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:cityway/guide_service.dart';
import 'package:cityway/route_service.dart';

void main(){
  const origin=LatLng(43.25,76.945);
  const places=[
    GuideOption('park','Park','Парки',origin),
    GuideOption('cafe','Cafe','Кофе',origin,favorite:true),
    GuideOption('old','Old park','Парки',origin,visited:true),
  ];
  test('zero budget, new places only, visit schedule',(){
    final plan=GuideService.build(catalog:places,origin:origin,interests:{'Парки','Кофе'},budget:0,minutes:120,mode:RouteMode.walking,onlyNew:true,maxStops:1,startMinutes:600);
    expect(plan.stops.map((p)=>p.id),['park']);
    expect(plan.estimatedCost,0);
    expect(plan.visits.single.arrival,600);
    expect(plan.visits.single.departure,640);
  });
  test('alternative excludes previous places',(){
    final plan=GuideService.build(catalog:places,origin:origin,interests:{'Парки'},budget:0,minutes:120,mode:RouteMode.walking,exclude:{'park'});
    expect(plan.stops.map((p)=>p.id),['old']);
  });
  test('invalid dates cannot enter a saved plan',(){
    expect(GuideConfig.validDate('2027-02-30'),isNull);
    expect(GuideConfig.validDate('2028-02-29'),'2028-02-29');
    expect(GuideConfig.validDate(null),isNull);
  });
  test('configuration survives serialization',(){
    const cfg=GuideConfig(budget:9000,hours:4,startMinutes:720,mode:RouteMode.bus,onlyNew:true,tripDate:'2027-01-15');
    final restored=GuideConfig.fromJson(cfg.toJson());
    expect(restored.toJson(),cfg.toJson());
  });
}
