import 'dart:convert';
import 'package:flutter/material.dart';

const collectionIcons=<IconData>[Icons.favorite_outline,Icons.coffee_outlined,Icons.park_outlined,Icons.restaurant_outlined,Icons.museum_outlined,Icons.explore_outlined];
const collectionColors=<Color>[Color(0xffb65c86),Color(0xff9a6640),Color(0xff36876b),Color(0xffc27343),Color(0xff7660cb),Color(0xff427baf)];

class PlaceCollection{
  final String id,name;
  final int style;
  final List<String> places;
  const PlaceCollection({required this.id,required this.name,required this.style,required this.places});
  PlaceCollection add(String place)=>PlaceCollection(id:id,name:name,style:style,places:[...places,if(!places.contains(place))place]);
  PlaceCollection remove(String place)=>PlaceCollection(id:id,name:name,style:style,places:places.where((p)=>p!=place).toList());
  Map<String,dynamic> toJson()=>{'id':id,'name':name,'style':style,'places':places};
  static String encode(List<PlaceCollection> items)=>jsonEncode(items.map((x)=>x.toJson()).toList());
  static void validate(Object? raw){
    if(raw==null)return;
    if(raw is! String)throw const FormatException('Некорректные коллекции');
    final list=jsonDecode(raw);
    if(list is! List)throw const FormatException('Некорректные коллекции');
    final ids=<String>{};
    for(final item in list){
      if(item is! Map||item['id'] is! String||item['name'] is! String||item['style'] is! int||item['places'] is! List)throw const FormatException('Некорректная коллекция');
      if(!ids.add(item['id'] as String)||(item['name'] as String).trim().isEmpty||(item['name'] as String).length>45||(item['style'] as int)<0||(item['style'] as int)>=collectionIcons.length||(item['places'] as List).any((p)=>p is! String))throw const FormatException('Некорректная коллекция');
    }
  }
  static List<PlaceCollection> decode(String? raw){
    if(raw==null)return [];
    try{validate(raw);return (jsonDecode(raw) as List).map((item)=>PlaceCollection(id:item['id'] as String,name:item['name'] as String,style:item['style'] as int,places:(item['places'] as List).cast<String>().toSet().toList())).toList();}
    catch(_){return [];}
  }
}
class RecentPlaces{
  static const limit=30;
  static List<String> normalize(Iterable<String> ids)=>ids.where((id)=>id.isNotEmpty).toSet().take(limit).toList();
  static List<String> add(List<String> ids,String id)=>normalize([id,...ids]);
}
class SearchWords{
  static String normalize(String value)=>value.toLowerCase().replaceAll('ё','е');
  static bool matches(String text,String query){
    final normalized=normalize(text);
    return normalize(query).trim().split(RegExp(r'\s+')).every(normalized.contains);
  }
}
