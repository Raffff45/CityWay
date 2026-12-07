import 'dart:convert';

/// Local cosmetic currency. Claims are retained even when source data is deleted.
class CityWallet {
  CityWallet({this.balance = 0, Set<String>? claimed, Set<String>? owned,
    this.theme = 'violet', this.frame = 'none', this.badge = 'none',
    List<Map<String,dynamic>>? history})
    : claimed = claimed ?? <String>{},
      owned = owned ?? <String>{},
      history = history ?? <Map<String,dynamic>>[];
  int balance;
  final Set<String> claimed, owned;
  String theme, frame, badge;
  final List<Map<String,dynamic>> history;

  static CityWallet decode(String? raw) {
    try {
      final m = jsonDecode(raw ?? '{}') as Map;
      Set<String> strings(String k) =>
          (m[k] as List? ?? []).whereType<String>().toSet();
      final owned = strings('owned');
      String active(String key, String fallback) {
        final v = m[key];
        return v is String && owned.contains(v) &&
            cityRewards.any((r) => r.id == v && r.kind == key) ? v : fallback;
      }
      return CityWallet(balance: (m['balance'] as int? ?? 0).clamp(0, 1000000000).toInt(),
        claimed: strings('claimed'), owned: owned,
        theme: active('theme','violet'), frame: active('frame','none'),
        badge: active('badge','none'),
        history: (m['history'] as List? ?? []).whereType<Map>()
            .map((v) => Map<String,dynamic>.from(v)).take(60).toList());
    } catch (_) { return CityWallet(); }
  }

  String encode() => jsonEncode({'balance': balance, 'claimed': claimed.toList(),
    'owned': owned.toList(), 'theme': theme, 'frame': frame, 'badge': badge,
    'history': history});

  void _record(String title, int amount) {
    history.insert(0, {'title':title,'amount':amount,'date':DateTime.now().toIso8601String()});
    if (history.length > 60) history.removeRange(60, history.length);
  }

  int grant(String id, int amount, String title) {
    if (id.isEmpty || amount <= 0 || !claimed.add(id)) return 0;
    balance += amount;
    _record(title, amount);
    return amount;
  }

  // Local calendar days, normalized to UTC midnight for DST-safe day arithmetic.
  static DateTime day(DateTime date)=>DateTime.utc(date.year,date.month,date.day);
  static String dayKey(DateTime date)=>day(date).toIso8601String().split('T').first;
  bool checkedIn(DateTime date)=>claimed.contains('daily:check-in:${dayKey(date)}');
  int streak(DateTime date){
    var cursor=day(date);
    if(!checkedIn(cursor))cursor=cursor.subtract(const Duration(days:1));
    var count=0;
    while(checkedIn(cursor)){
      count++;
      cursor=cursor.subtract(const Duration(days:1));
    }
    return count;
  }
  int checkIn(DateTime date){
    final reward=grant('daily:check-in:${dayKey(date)}',15,'Ежедневный бонус');
    if(reward==0)return 0;
    final count=streak(date);
    return reward+(count>0&&count%7==0
      ?grant('daily:streak:${dayKey(date)}',75,'Серия из $count дней'):0);
  }
  bool missionDone(CityMission mission,DateTime date)=>
      claimed.contains('daily:done:${dayKey(date)}:${mission.id}');
  bool missionClaimed(CityMission mission,DateTime date)=>
      claimed.contains('daily:reward:${dayKey(date)}:${mission.id}');
  int claimMission(CityMission mission,DateTime date){
    if(!cityMissions.contains(mission)||!missionDone(mission,date))return 0;
    return grant('daily:reward:${dayKey(date)}:${mission.id}',mission.coins,mission.name);
  }
  void _markMission(String id,DateTime? date,int earned){
    if(date!=null&&earned>0)claimed.add('daily:done:${dayKey(date)}:$id');
  }

  int collect({required bool onboarded, required Iterable<String> visits,
    required Iterable<Map<String,dynamic>> reviews, required bool savedRoute,
    required Iterable<String> photoPlaces, required Iterable<String> achievements, DateTime? activityDate}) {
    var total = 0;
    if (onboarded) total += grant('welcome',100,'Приветственный бонус');
    for (final id in visits) {
      final earned=grant('visit:$id',40,'Новое посещённое место');
      total+=earned;_markMission('visit',activityDate,earned);
    }
    for (final r in reviews) {
      final id = r['place'];
      if (id is! String || id.isEmpty) continue;
      final earned=grant('review:$id',25,'Отзыв о месте');
      total+=earned;_markMission('review',activityDate,earned);
      if (r['photo'] is String && (r['photo'] as String).isNotEmpty) {
        total += grant('review-photo:$id',20,'Фото к отзыву');
      }
    }
    for (final id in photoPlaces) {
      if(id.isNotEmpty){final earned=grant('diary:$id',25,'Фотодневник места');total+=earned;_markMission('diary',activityDate,earned);}
    }
    if (savedRoute) total += grant('first-route',60,'Первый сохранённый маршрут');
    for (final id in achievements) {
      total += grant('achievement:$id',50,'Новое достижение');
    }
    return total;
  }

  bool buy(CityReward item) {
    if (!cityRewards.contains(item) || owned.contains(item.id) || balance < item.price) return false;
    balance -= item.price;
    owned.add(item.id);
    _record(item.name,-item.price);
    equip(item);
    return true;
  }

  String active(String kind) => switch(kind) {
    'theme' => theme, 'frame' => frame, 'badge' => badge, _ => '',
  };

  bool equip(CityReward item) {
    if (!cityRewards.contains(item) || !owned.contains(item.id)) return false;
    switch (item.kind) {
      case 'theme': theme = item.id; break;
      case 'frame': frame = item.id; break;
      case 'badge': badge = item.id; break;
      default: return false;
    }
    return true;
  }
  void reset(String kind) {
    switch(kind) {
      case 'theme': theme = 'violet'; break;
      case 'frame': frame = 'none'; break;
      case 'badge': badge = 'none'; break;
    }
  }
}

class CityReward {
  const CityReward(this.id,this.kind,this.name,this.description,this.price,this.color);
  final String id,kind,name,description;
  final int price,color;
}

const cityRewards = [
  CityReward('emerald','theme','Изумруд','Зелёные акценты интерфейса',180,0xff168363),
  CityReward('ocean','theme','Океан','Глубокий синий акцент',220,0xff246ab9),
  CityReward('sunset','theme','Закат','Тёплый коралловый акцент',260,0xffb64b43),
  CityReward('lavender','theme','Лаванда','Нежная сиреневая палитра',320,0xff8a568e),
  CityReward('graphite','theme','Графит','Строгое монохромное оформление',380,0xff48535e),
  CityReward('gold-frame','frame','Золотая рамка','Золотое кольцо вокруг аватара',150,0xffd49b28),
  CityReward('aurora-frame','frame','Северное сияние','Градиентная рамка профиля',280,0xff6855db),
  CityReward('ice-frame','frame','Ледяной кристалл','Голубое переливающееся кольцо',230,0xff2c8db9),
  CityReward('rose-frame','frame','Розовое золото','Тёплая розовая рамка',250,0xffb96d83),
  CityReward('explorer','badge','Исследователь','Значок в личном профиле',120,0xff6455d5),
  CityReward('legend','badge','Легенда города','Эксклюзивный значок профиля',500,0xffb98627),
  CityReward('photographer','badge','Фотограф','Значок любителя фотодневников',180,0xff267c83),
  CityReward('wanderer','badge','Странник','Значок любителя новых маршрутов',220,0xff8562bb),
];

class CityMission {
  const CityMission(this.id,this.name,this.description,this.coins);
  final String id,name,description;
  final int coins;
}
const cityMissions=[
  CityMission('visit','Новое открытие','Отметь новое место как посещённое',20),
  CityMission('review','Голос города','Оставь первый отзыв о новом для отзывов месте',15),
  CityMission('diary','Кадр дня','Добавь фото в дневник места, за которое ещё не было награды',20),
];
