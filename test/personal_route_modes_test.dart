import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/route_service.dart';
import 'package:cityway/guide_service.dart';

void main(){
  test('active personal route modes contain only walking and driving',(){
    expect(RouteService.personalModes,[RouteMode.walking,RouteMode.driving]);
  });
  test('legacy bus mode and unknown values safely fall back to walking',(){
    expect(RouteService.personalMode('bus'),RouteMode.walking);
    expect(RouteService.personalMode(null),RouteMode.walking);
    expect(RouteService.personalMode('driving'),RouteMode.driving);
    expect(GuideConfig.fromJson({'mode':'bus'}).mode,RouteMode.walking);
    expect(const GuideConfig(mode:RouteMode.bus).toJson()['mode'],'walking');
  });
}
