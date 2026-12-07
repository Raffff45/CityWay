import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/design_assets.dart';

void main(){
  final installed={for(var i=1;i<=100;i++)StitchPhotos.key(i)};
  test('Stitch pack covers all 100 unique images',(){
    final covered=<String>{
      for(final range in StitchPhotos.ranges.values)
        for(var i=range.$1;i<=range.$2;i++)StitchPhotos.key(i),
      for(final n in StitchPhotos.landmarks.values)StitchPhotos.key(n),
    };
    expect(covered,installed);
    expect(installed.every(StitchPhotos.isKey),isTrue);
    expect(StitchPhotos.isKey('stitch_000'),isFalse);
    expect(StitchPhotos.isKey('stitch_101'),isFalse);
  });
  test('category illustrations are stable, distinct and confined to category',(){
    for(final entry in StitchPhotos.ranges.entries){
      final keys=StitchPhotos.candidates('osm/node/123',entry.key,installed);
      expect(keys.length,15);
      expect(keys.toSet().length,15);
      expect(keys,StitchPhotos.candidates('osm/node/123',entry.key,installed));
      expect(keys.toSet(),{for(var n=entry.value.$1;n<=entry.value.$2;n++)StitchPhotos.key(n)});
    }
  });
  test('landmarks use their exact numbered illustration, never another landmark',(){
    for(final item in StitchPhotos.landmarks.entries){
      expect(StitchPhotos.candidates(item.key,'Места',installed),[StitchPhotos.key(item.value)]);
    }
    expect(StitchPhotos.candidates('cathedral','Места',{'stitch_091'}),isEmpty);
  });
  test('partial or missing assets preserve safe fallback',(){
    expect(StitchPhotos.candidates('cafe','Кофе',{}),isEmpty);
    expect(StitchPhotos.candidates('cafe','Кофе',{'stitch_010','stitch_016'}),['stitch_010']);
  });
}
