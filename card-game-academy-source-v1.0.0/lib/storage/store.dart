// Versioned local storage. Everything stays on the device; nothing is synced.
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

const int kSchemaVersion = 1;
const String _kKey = 'cga.data';

class LocalStore {
  LocalStore._(this._prefs);
  final SharedPreferences? _prefs;

  static Future<LocalStore> open() async {
    try {
      return LocalStore._(await SharedPreferences.getInstance());
    } catch (_) {
      // Storage unavailable (e.g. private browsing): run in memory only.
      return LocalStore._(null);
    }
  }

  bool get persistent => _prefs != null;

  Map<String, dynamic> load() {
    final raw = _prefs?.getString(_kKey);
    if (raw == null) return {'schemaVersion': kSchemaVersion};
    try {
      return migrate(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return {'schemaVersion': kSchemaVersion};
    }
  }

  Future<void> save(Map<String, dynamic> data) async {
    data['schemaVersion'] = kSchemaVersion;
    await _prefs?.setString(_kKey, jsonEncode(data));
  }

  /// Upgrades older saved data to the current schema.
  static Map<String, dynamic> migrate(Map<String, dynamic> data) {
    var v = (data['schemaVersion'] as num?)?.toInt() ?? 0;
    if (v < 1) {
      // v0 (pre-release) stored a single profile at the top level.
      if (data.containsKey('progress') && !data.containsKey('profiles')) {
        data['profiles'] = [
          {'id': 'p1', 'name': 'Player 1', 'progress': data.remove('progress')},
        ];
      }
      v = 1;
    }
    data['schemaVersion'] = v;
    return data;
  }
}
