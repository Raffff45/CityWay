/// Passport collections reference stable IDs in the bundled CityWay catalog.
/// Earned stamps use the same persistent ledger as unique visit rewards.
class CityStamp {
  const CityStamp(this.id,this.name,this.collection,this.rarity,this.coins);
  final String id,name,collection,rarity;
  final int coins;
}

class PassportCollection {
  const PassportCollection(this.id,this.name,this.subtitle,this.coins);
  final String id,name,subtitle;
  final int coins;
  Iterable<CityStamp> get stamps=>cityStamps.where((s)=>s.collection==id);
  int progress(Set<String> claims)=>stamps.where((s)=>stampEarned(s,claims)).length;
  bool complete(Set<String> claims)=>progress(claims)==stamps.length;
  String get claimId=>'passport:collection:$id';
}

const passportCollections=[
  PassportCollection('historic','Исторический центр','Архитектура и история Алматы',120),
  PassportCollection('culture','Культурный маршрут','Театры и музей города',160),
  PassportCollection('panorama','Город открытий','Панорамы и необычные здания',160),
];

const cityStamps=[
  CityStamp('panfilov_park','Парк Панфилова','historic','Обычный',10),
  CityStamp('cathedral','Вознесенский собор','historic','Редкий',20),
  CityStamp('hotel_kazakhstan','Гостиница Казахстан','historic','Редкий',20),
  CityStamp('republic_palace','Дворец Республики','historic','Редкий',20),
  CityStamp('theatre','Театр Абая','culture','Редкий',20),
  CityStamp('auezov_theatre','Театр Ауэзова','culture','Обычный',10),
  CityStamp('central_museum','Центральный музей','culture','Редкий',20),
  CityStamp('sats_theatre','Театр Сац','culture','Обычный',10),
  CityStamp('kok_tobe_tower','Кок-Тобе','panorama','Легендарный',35),
  CityStamp('circus','Государственный цирк','panorama','Обычный',10),
  CityStamp('schoolchildren_palace','Дворец школьников','panorama','Редкий',20),
];

bool stampEarned(CityStamp stamp,Set<String> claims)=>claims.contains('visit:${stamp.id}');
String stampRewardId(CityStamp stamp)=>'passport:stamp:${stamp.id}';
int passportCount(Set<String> claims)=>cityStamps.where((s)=>stampEarned(s,claims)).length;
int passportPending(Set<String> claims)=>cityStamps.where((s)=>stampEarned(s,claims)&&!claims.contains(stampRewardId(s))).length+
    passportCollections.where((c)=>c.complete(claims)&&!claims.contains(c.claimId)).length;
