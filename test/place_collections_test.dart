import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/place_collections.dart';

void main(){
  test('collections retain order and prevent repeated places',(){
    const item=PlaceCollection(id:'1',name:'Park',style:2,places:['a']);
    final changed=item.add('b').add('a').remove('b');
    expect(changed.places,['a']);
    final restored=PlaceCollection.decode(PlaceCollection.encode([changed]));
    expect(restored.single.name,'Park');expect(restored.single.places,['a']);
  });
  test('recent places cap at 30 and move existing place to front',(){
    final ids=List.generate(40,(i)=>'$i');
    final result=RecentPlaces.add(ids,'4');
    expect(result.first,'4');expect(result.length,30);expect(result.toSet().length,30);
  });
  test('search ignores word order, case and yo spelling',(){
    expect(SearchWords.matches('Зелёный парк Алматы','алматы зеленый'),isTrue);
    expect(SearchWords.matches('Парк Алматы','кафе алматы'),isFalse);
  });
}
