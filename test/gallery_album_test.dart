import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/gallery_album.dart';

void main(){
  test('legacy photo remains readable',(){
    expect(GalleryAlbum.photos({'photo':'old'}),['old']);
  });
  test('explicit empty album overrides legacy image',(){
    expect(GalleryAlbum.photos({'photo':'old','photos':[]}),isEmpty);
  });
  test('album has at most six distinct images and no duplicated legacy photo',(){
    final fields=GalleryAlbum.fields(['a','a','b','c','d','e','f','g']);
    expect(GalleryAlbum.photos(fields),['a','b','c','d','e','f']);
    expect(fields['photo'],isNull);
  });
  test('invalid types in old list do not crash gallery',(){
    expect(GalleryAlbum.photos({'photos':[null,42,'','a']}),['a']);
  });
}
