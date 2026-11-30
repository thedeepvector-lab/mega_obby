import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/player_data.dart';

/// Local persistence with a rolling backup so an interrupted write or a
/// corrupted value never wipes progress (PRD §11, §17).
class SaveStore {
  static const _key = 'mega_obby.save';
  static const _backupKey = 'mega_obby.save.backup';

  SharedPreferences? _prefs;

  Future<PlayerData> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('prefs unavailable: $e');
      return PlayerData.fresh();
    }
    for (final k in const [_key, _backupKey]) {
      final raw = _prefs!.getString(k);
      if (raw == null || raw.isEmpty) continue;
      try {
        final j = jsonDecode(raw);
        if (j is Map<String, dynamic>) return PlayerData.fromJson(j);
      } catch (e) {
        debugPrint('save "$k" unreadable, trying backup: $e');
      }
    }
    return PlayerData.fresh();
  }

  Future<void> save(PlayerData data) async {
    final p = _prefs;
    if (p == null) return;
    try {
      final raw = jsonEncode(data.toJson());
      final previous = p.getString(_key);
      if (previous != null && previous.isNotEmpty) {
        await p.setString(_backupKey, previous);
      }
      await p.setString(_key, raw);
    } catch (e) {
      debugPrint('save failed: $e');
    }
  }

  Future<void> wipe() async {
    final p = _prefs;
    if (p == null) return;
    await p.remove(_key);
    await p.remove(_backupKey);
  }
}
