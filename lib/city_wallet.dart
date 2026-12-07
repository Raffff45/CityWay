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

  int collect({required bool onboarded, required Iterable<String> visits,
    required Iterable<Map<String,dynamic>> reviews, required bool savedRoute,
    required Iterable<String> photoPlaces, required Iterable<String> achievements}) {
    var total = 0;
    if (onboarded) total += grant('welcome',100,'Приветственный бонус');
    for (final id in visits) {
      total += grant('visit:$id',40,'Новое посещённое место');
    }
    for (final r in reviews) {
      final id = r['place'];
      if (id is! String || id.isEmpty) continue;
      total += grant('review:$id',25,'Отзыв о месте');
      if (r['photo'] is String && (r['photo'] as String).isNotEmpty) {
        total += grant('review-photo:$id',20,'Фото к отзыву');
      }
    }
    for (final id in photoPlaces) {
      if (id.isNotEmpty) total += grant('diary:$id',25,'Фотодневник места');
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
  CityReward('gold-frame','frame','Золотая рамка','Золотое кольцо вокруг аватара',150,0xffd49b28),
  CityReward('aurora-frame','frame','Северное сияние','Градиентная рамка профиля',280,0xff6855db),
  CityReward('explorer','badge','Исследователь','Значок в личном профиле',120,0xff6455d5),
  CityReward('legend','badge','Легенда города','Эксклюзивный значок профиля',500,0xffb98627),
];
