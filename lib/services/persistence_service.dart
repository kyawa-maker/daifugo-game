import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Thin wrapper around SharedPreferences for game data persistence.
class PersistenceService {
  static const _keyNickname = 'nickname';
  static const _keyHistory  = 'game_history';

  // ── Nickname ──────────────────────────────────────────────────────────────

  Future<String> loadNickname() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyNickname) ?? 'あなた';
  }

  Future<void> saveNickname(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyNickname, name.trim().isEmpty ? 'あなた' : name.trim());
  }

  // ── Game history ──────────────────────────────────────────────────────────

  Future<List<Map<String, int>>> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyHistory);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.cast<Map<String, dynamic>>().map((m) {
        return {'humanRank': m['humanRank'] as int, 'playerCount': m['playerCount'] as int};
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveHistory(List<Map<String, int>> history) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyHistory, jsonEncode(history));
  }

  Future<void> appendResult(int humanRank, int playerCount) async {
    final history = await loadHistory();
    history.add({'humanRank': humanRank, 'playerCount': playerCount});
    if (history.length > 10) history.removeAt(0);
    await saveHistory(history);
  }
}
