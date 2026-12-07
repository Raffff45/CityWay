import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

/// Local storage. The old preferences are retained for recovery.
class LocalStore {
  LocalStore._(this._db);
  final Database _db;
  final _lastWritten=<String,String>{};
  static const keys = ['name','dark','avatar','onboarded','favorites','visited',
    'stops','posts','reviews','savedRoutes','osm','guide_interests'];
  static const collections = ['favorites','visited','stops','posts','reviews',
    'savedRoutes','osm','guide_interests','recent_places'];

  static Future<LocalStore> open(SharedPreferences legacy) async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return openAt('${dir.path}${Platform.pathSeparator}cityway.sqlite', legacy);
  }

  /// Explicit path for isolated tests and local recovery tools.
  static LocalStore openAt(String path, SharedPreferences legacy) {
    final db = sqlite3.open(path);
    try {
      db.execute('PRAGMA busy_timeout = 3000');
      db.execute('CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
      db.execute('CREATE TABLE IF NOT EXISTS entries (collection TEXT NOT NULL, position INTEGER NOT NULL, value TEXT NOT NULL, PRIMARY KEY(collection, position))');
      final store = LocalStore._(db);
      if (store._readSetting('_migration_v1') != true) {
        final old = <String, Object?>{};
        for (final key in backupKeys) {
          final value = legacy.get(key);
          if (value != null) old[key] = value;
        }
        store._write({...old, '_migration_v1': true});
      }
      // Warm the comparison cache after opening so the first profile edit
      // does not rewrite already stored photos or thousands of OSM rows.
      for(final key in backupKeys){
        final value=store._read(key);
        if(value!=null){
          final normalized=collections.contains(key)&&value is String?jsonDecode(value):value;
          store._lastWritten[key]=jsonEncode(normalized);
        }
      }
      return store;
    } catch (_) {
      db.dispose();
      rethrow;
    }
  }

  Object? _readSetting(String key) {
    final rows = _db.select('SELECT value FROM settings WHERE key = ?', [key]);
    return rows.isEmpty ? null : jsonDecode(rows.first['value'] as String);
  }

  Object? _read(String key) {
    if (!collections.contains(key)) return _readSetting(key);
    final rows = _db.select('SELECT value FROM entries WHERE collection = ? ORDER BY position', [key]);
    final values = rows.map((r) => jsonDecode(r['value'] as String)).toList();
    return ['posts','reviews','savedRoutes','osm'].contains(key)
        ? jsonEncode(values) : values.cast<String>();
  }

  String? getString(String key) => _read(key) as String?;
  bool? getBool(String key) => _read(key) as bool?;
  List<String>? getStringList(String key) => (_read(key) as List?)?.cast<String>();

  void _write(Map<String, Object?> values) {
    // Avoid rewriting the whole catalog and photo diary on every bookmark
    // or theme change. Publish the write cache only after a successful commit.
    final changed=<String,Object?>{};
    final encoded=<String,String>{};
    for(final entry in values.entries){
      final normalized=collections.contains(entry.key)&&entry.value is String?jsonDecode(entry.value as String):entry.value;
      final value=jsonEncode(normalized);
      if(_lastWritten[entry.key]!=value){
        changed[entry.key]=entry.value;
        encoded[entry.key]=value;
      }
    }
    if(changed.isEmpty)return;
    _db.execute('BEGIN IMMEDIATE');
    try {
      for (final entry in changed.entries) {
        final key = entry.key;
        final value = entry.value;
        if (collections.contains(key)) {
          final list = value is String ? jsonDecode(value) as List : (value as List? ?? []);
          _db.execute('DELETE FROM entries WHERE collection = ?', [key]);
          final stmt = _db.prepare('INSERT INTO entries(collection, position, value) VALUES (?, ?, ?)');
          try {
            for (var i = 0; i < list.length; i++) {
              stmt.execute([key, i, jsonEncode(list[i])]);
            }
          } finally {
            stmt.dispose();
          }
        } else {
          _db.execute('INSERT OR REPLACE INTO settings(key, value) VALUES (?, ?)', [key, jsonEncode(value)]);
        }
      }
      _db.execute('COMMIT');
      _lastWritten.addAll(encoded);
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  static const backupKeys=[...keys,'mode','guide_config','trip_date','visit_dates','place_collections','recent_places','travel_expenses','travel_budget','city_wallet'];
  Map<String,Object?> snapshot()=>{for(final k in backupKeys)k:_read(k)};
  void restoreSnapshot(Map<String,Object?> values){
    // All keys are explicitly whitelisted, including null settings. No SQL
    // or arbitrary settings supplied by the backup can be executed.
    if(!backupKeys.every(values.containsKey))throw const FormatException('Неполная резервная копия');
    _write({for(final k in backupKeys)if(k!='city_wallet'||values[k]!=null)k:values[k]});
  }
  void save(Map<String, Object?> values) => _write(values);
  void setStringList(String key, List<String> value) => _write({key: value});
  void setBool(String key, bool value) => _write({key: value});
  void close() => _db.dispose();
}
