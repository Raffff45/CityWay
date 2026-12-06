import 'package:cityway/catalog.dart';
import 'package:cityway/route_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('original catalog remains present with unique valid IDs', () {
    expect(initialCatalog.length, greaterThanOrEqualTo(410));
    expect(initialCatalog.map((p) => p['id']).toSet().length, initialCatalog.length);
    for (final p in initialCatalog) {
      expect(p['name'], isNotEmpty);
      expect((p['lat'] as num).abs(), lessThanOrEqualTo(90));
      expect((p['lon'] as num).abs(), lessThanOrEqualTo(180));
    }
  });
  test('route shape decoder handles origin and invalid shape', () {
    final points = RouteService.decodeShape('??');
    expect(points.length, 1);
    expect(points.first.latitude, 0);
    expect(points.first.longitude, 0);
    expect(() => RouteService.decodeShape('_'), throwsFormatException);
  });
}
