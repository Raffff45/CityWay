import 'dart:math' as math;
import 'package:latlong2/latlong.dart';

class MapGroup<T>{
  final LatLng center;
  final List<T> items;
  const MapGroup(this.center,this.items);
}

/// Projected grid retains every place, including coincident coordinates.
List<MapGroup<T>> groupMapPoints<T>(List<T> items,LatLng Function(T) point,double zoom,{bool Function(T)? keepSeparate}){
  final scale=256*math.pow(2,zoom.floor().clamp(0,20)).toDouble();
  final cells=<(int,int),List<T>>{};
  final groups=<MapGroup<T>>[];
  for(final item in items){
    final p=point(item);
    if(keepSeparate?.call(item)==true){groups.add(MapGroup(p,[item]));continue;}
    final lat=p.latitude.clamp(-85.0,85.0)*math.pi/180;
    final x=(p.longitude+180)/360*scale;
    final y=(1-math.log(math.tan(lat)+1/math.cos(lat))/math.pi)/2*scale;
    (cells[((x/48).floor(),(y/48).floor())]??=[]).add(item);
  }
  for(final cell in cells.values){
    final lat=cell.fold<double>(0,(n,v)=>n+point(v).latitude)/cell.length;
    final lon=cell.fold<double>(0,(n,v)=>n+point(v).longitude)/cell.length;
    groups.add(MapGroup(LatLng(lat,lon),List.unmodifiable(cell)));
  }
  return groups;
}
