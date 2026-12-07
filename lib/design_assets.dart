// Locally bundled AI-generated demo illustrations, not verified venue photos.
const generatedPhotoKeys = <String>{
  'avatar', 'avatar_man', 'avatar_traveler', 'coffee', 'kok', 'park',
  'restaurant', 'pastry', 'evening', 'picnic',
};
String localPhoto(String key) => 'assets/photos/$key.jpg';


/// Category illustrations from the numbered Stitch visual pack.
/// These are not documentary photographs of the named businesses.
class StitchPhotos {
  static const landmarks=<String,int>{
    'kok_tobe_tower':91,'cathedral':92,'panfilov_park':93,'theatre':94,
    'auezov_theatre':95,'central_museum':96,'hotel_kazakhstan':97,
    'republic_palace':98,'circus':99,'schoolchildren_palace':100,
  };
  static const ranges=<String,(int,int)>{
    'Кофе':(1,15),'Рестораны':(16,30),'Парки':(31,45),
    'Культура':(46,60),'Отдых':(61,75),'Магазины':(76,90),
  };
  static String key(int index)=>'stitch_${index.toString().padLeft(3,'0')}';
  static bool isKey(String key)=>RegExp(r'^stitch_(00[1-9]|0[1-9][0-9]|100)$').hasMatch(key);
  /// Stable across sessions and catalog ordering; no randomized String.hashCode.
  static int stableIndex(String id,int count){
    var value=0;
    for(final unit in id.codeUnits){value=(value*31+unit)%2147483647;}
    return value%count;
  }
  /// Only use installed images. Keep exact landmarks separate from generic places.
  static List<String> candidates(String id,String category,Set<String> available){
    final exact=landmarks[id];
    if(exact!=null){final image=key(exact);return available.contains(image)?[image]:const [];}
    final range=ranges[category]??(46,60);
    final count=range.$2-range.$1+1;
    final offset=stableIndex(id,count);
    final result=<String>[
      for(var i=0;i<count;i++)key(range.$1+(offset+i)%count),
    ];
    return result.where(available.contains).toList(growable:false);
  }
}
