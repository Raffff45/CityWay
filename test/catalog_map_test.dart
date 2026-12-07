import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:cityway/catalog_service.dart';
import 'package:cityway/map_groups.dart';

void main(){
  test('clustering preserves all 2000 points and the selected place',(){
    final ids=List.generate(2000,(i)=>i);
    final groups=groupMapPoints(ids,(i)=>LatLng(43.2+i*.00001,76.9),12,keepSeparate:(i)=>i==42);
    expect(groups.expand((g)=>g.items).toSet(),ids.toSet());
    expect(groups.expand((g)=>g.items).length,2000);
    expect(groups.any((g)=>g.items.length==1&&g.items.single==42),isTrue);
    expect(groups.length,lessThan(2000));
  });
  test('coincident points remain accessible at high zoom',(){
    final groups=groupMapPoints([1,2,3],(_)=>const LatLng(43.25,76.9),18);
    expect(groups.single.items,[1,2,3]);
  });
  test('catalog decodes named points and areas and deduplicates IDs',(){
    final node={'type':'node','id':1,'lat':43.25,'lon':76.9,'tags':{'name':'Кафе','amenity':'cafe'}};
    final raw=jsonEncode({'elements':[node,node,{'type':'way','id':1,'center':{'lat':43.26,'lon':76.9},'tags':{'name':'Музей','tourism':'museum'}},{'type':'node','id':2,'tags':{'name':'Без координат'}}]});
    final places=CatalogService.parse(raw);
    expect(places.length,2);
    expect(places.map((p)=>p['category']),['Кофе','Культура']);
  });
  test('partial OSM response cannot silently replace a catalog',(){
    expect(()=>CatalogService.parse('{"remark":"timeout","elements":[]}'),throwsFormatException);
  });
}
