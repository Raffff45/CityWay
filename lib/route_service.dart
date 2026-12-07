import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:latlong2/latlong.dart';

enum RouteMode { walking, driving, bus }

enum JourneyKind { walk, bus, trolleybus, metro, arrival }

class JourneyStop {
  final String name;
  final LatLng point;
  const JourneyStop(this.name,this.point);
}

/// A particular direction with its own ordered stops. Alternatives are not
/// mixed with the stop sequence or duration of the recommended ride.
class JourneyRide {
  final JourneyKind kind;
  final String ref,title,direction;
  final List<JourneyStop> stops;
  final double minutes;
  final bool partial;
  const JourneyRide({required this.kind,required this.ref,required this.title,
    required this.direction,required this.stops,required this.minutes,this.partial=false});
  List<LatLng> get points=>stops.map((s)=>s.point).toList();
}

class JourneyStage {
  final JourneyKind kind;
  final String from,to;
  final List<LatLng> points;
  final double minutes,meters;
  final JourneyRide? ride;
  final List<JourneyRide> alternatives;
  const JourneyStage({required this.kind,required this.from,required this.to,
    required this.points,required this.minutes,required this.meters,
    this.ride,this.alternatives=const []});
}

class RoadRoute {
  const RoadRoute({required this.points, required this.km, required this.seconds, this.instructions = const [], this.schematic = false, this.stages = const [], this.alternatives = const []});

  final List<LatLng> points;
  final double km;
  final double seconds;
  final List<String> instructions;
  final bool schematic;
  final List<JourneyStage> stages;
  final List<RoadRoute> alternatives;
}

/// HTTPS-запрос к Valhalla. Координаты передаются только при запросе маршрута.
/// Публичный сервер предназначен для небольшого количества тестовых запросов.
class RouteService {
  // Bus remains in the legacy enum for archived transit code and old backups.
  static const personalModes=<RouteMode>[RouteMode.walking,RouteMode.driving];
  static RouteMode personalMode(Object? stored)=>stored=='driving'?RouteMode.driving:RouteMode.walking;
  static Future<RoadRoute> build({
    required LatLng origin,
    required List<LatLng> stops,
    required RouteMode mode,
  }) async {
    if (stops.isEmpty) throw ArgumentError('No destination');
    if (mode == RouteMode.bus) throw ArgumentError('Use TransitService for buses');
    final payload = {
      'locations': [
        for (final point in [origin, ...stops])
          {'lat': point.latitude, 'lon': point.longitude, 'type': 'break'},
      ],
      'costing': mode == RouteMode.walking ? 'pedestrian' : 'auto',
      'units': 'kilometers',
      'directions_type': 'none',
    };
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      return await (() async {
        final uri = Uri.https('valhalla1.openstreetmap.de', '/route');
        final request = await client.postUrl(uri);
        request.headers.contentType = ContentType.json;
        request.headers.set('X-Client-Id', 'kz.cityway.cityway');
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        request.write(jsonEncode(payload));
        final response = await request.close();
        final body = await response.transform(utf8.decoder).join();
        if (response.statusCode != 200) {
          throw HttpException('Routing HTTP ${response.statusCode}');
        }
        final json = jsonDecode(body) as Map<String, dynamic>;
        final trip = json['trip'] as Map<String, dynamic>;
        if (trip['status'] != 0) throw const FormatException('No route');
        final summary = trip['summary'] as Map<String, dynamic>;
        final legs = trip['legs'] as List<dynamic>;
        final points = <LatLng>[
          for (final leg in legs)
            ...decodeShape(leg['shape'] as String),
        ];
        if (points.length < 2) throw const FormatException('Empty route');
        final km = (summary['length'] as num).toDouble();
        final seconds = (summary['time'] as num).toDouble();
        if (!km.isFinite || !seconds.isFinite || km < 0 || seconds < 0) {
          throw const FormatException('Invalid route summary');
        }
        return RoadRoute(points: List.unmodifiable(points), km: km, seconds: seconds);
      })().timeout(const Duration(seconds: 25));
    } finally {
      client.close(force: true);
    }
  }

  /// Valhalla возвращает polyline с точностью 6 знаков, а не 5.
  static List<LatLng> decodeShape(String shape) {
    var index = 0;
    var lat = 0;
    var lon = 0;
    int next() {
      var value = 0;
      var shift = 0;
      while (true) {
        if (index >= shape.length || shift > 30) {
          throw const FormatException('Invalid polyline');
        }
        final b = shape.codeUnitAt(index++) - 63;
        if (b < 0 || b > 63) throw const FormatException('Invalid polyline');
        value |= (b & 31) << shift;
        if (b < 32) break;
        shift += 5;
      }
      return (value & 1) == 1 ? ~(value >> 1) : value >> 1;
    }

    final points = <LatLng>[];
    while (index < shape.length) {
      lat += next();
      lon += next();
      final latitude = lat / 1e6;
      final longitude = lon / 1e6;
      if (latitude.abs() > 90 || longitude.abs() > 180) {
        throw const FormatException('Invalid coordinates');
      }
      points.add(LatLng(latitude, longitude));
    }
    return points;
  }
}
