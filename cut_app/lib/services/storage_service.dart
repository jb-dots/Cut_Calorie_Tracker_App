// lib/services/storage_service.dart

import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/food_entry.dart';
import '../models/user_profile.dart';

class StorageService {
  static const _keyLog = 'cutLog';
  static const _keyDate = 'cutDate';
  static const _keyHistory = 'cutHistoryByDate';
  static const _keyProfile = 'cutProfile';
  static const _keyOnboardingDone = 'cutOnboardingDone';
  static const _keyDeviceId = 'cutDeviceId';
  static const _keyAuthBypass = 'cutAuthBypass';

  final SharedPreferences _prefs;

  StorageService(this._prefs);

  /// Returns today's food log.
  List<FoodEntry> loadLog() {
    return loadFoodForDate(_todayStr());
  }

  /// Persists the full log to storage.
  Future<void> saveLog(List<FoodEntry> entries) async {
    await saveFoodForDate(_todayStr(), entries);
  }

  /// Clears the log for today.
  Future<void> clearLog() async {
    await clearFoodForDate(_todayStr());
  }

  List<FoodEntry> loadFoodForDate(String dayKey) {
    final history = _loadHistoryMap();
    final dayData = history[dayKey];
    if (dayData is! Map<String, dynamic>) {
      return [];
    }

    final rawFood = dayData['food'];
    if (rawFood is! List<dynamic>) {
      return [];
    }

    return rawFood
        .whereType<Map<dynamic, dynamic>>()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
        .map(FoodEntry.fromJson)
        .toList();
  }

  Future<void> saveFoodForDate(String dayKey, List<FoodEntry> entries) async {
    final history = _loadHistoryMap();
    final normalizedDay = _normalizeDayMap(history[dayKey]);
    normalizedDay['food'] = entries.map((e) => e.toJson()).toList();
    history[dayKey] = normalizedDay;
    await _saveHistoryMap(history);

    // Keep legacy keys in sync for compatibility with old reads.
    await _prefs.setString(_keyDate, dayKey);
    await _prefs.setString(_keyLog, jsonEncode(entries.map((e) => e.toJson()).toList()));
  }

  Future<void> clearFoodForDate(String dayKey) async {
    final history = _loadHistoryMap();
    final normalizedDay = _normalizeDayMap(history[dayKey]);
    normalizedDay['food'] = <Map<String, dynamic>>[];
    history[dayKey] = normalizedDay;
    await _saveHistoryMap(history);

    if (dayKey == _todayStr()) {
      await _prefs.setString(_keyDate, dayKey);
      await _prefs.setString(_keyLog, '[]');
    }
  }

  int loadWaterMlForDate(String dayKey) {
    final history = _loadHistoryMap();
    final dayData = history[dayKey];
    if (dayData is! Map<String, dynamic>) {
      return 0;
    }

    final value = dayData['waterMl'];
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }

  Future<void> saveWaterMlForDate(String dayKey, int waterMl) async {
    final history = _loadHistoryMap();
    final normalizedDay = _normalizeDayMap(history[dayKey]);
    normalizedDay['waterMl'] = waterMl < 0 ? 0 : waterMl;
    history[dayKey] = normalizedDay;
    await _saveHistoryMap(history);
  }

  Future<void> clearDayData(String dayKey) async {
    final history = _loadHistoryMap();
    history[dayKey] = {
      'food': <Map<String, dynamic>>[],
      'waterMl': 0,
    };
    await _saveHistoryMap(history);

    if (dayKey == _todayStr()) {
      await _prefs.setString(_keyDate, dayKey);
      await _prefs.setString(_keyLog, '[]');
    }
  }

  Map<String, dynamic> _loadHistoryMap() {
    _migrateLegacyIfNeeded();
    final raw = _prefs.getString(_keyHistory);
    if (raw == null || raw.isEmpty) {
      return <String, dynamic>{};
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {
      // Fallback below.
    }
    return <String, dynamic>{};
  }

  Future<void> _saveHistoryMap(Map<String, dynamic> history) async {
    await _prefs.setString(_keyHistory, jsonEncode(history));
  }

  void _migrateLegacyIfNeeded() {
    if (_prefs.containsKey(_keyHistory)) return;

    final rawLog = _prefs.getString(_keyLog);
    if (rawLog == null || rawLog.isEmpty) {
      _prefs.setString(_keyHistory, '{}');
      return;
    }

    final dayKey = _prefs.getString(_keyDate) ?? _todayStr();
    final migrated = <String, dynamic>{};
    List<dynamic> list;

    try {
      final parsed = jsonDecode(rawLog);
      if (parsed is List<dynamic>) {
        list = parsed;
      } else {
        list = const [];
      }
    } catch (_) {
      list = const [];
    }

    migrated[dayKey] = {
      'food': list,
      'waterMl': 0,
    };

    _prefs.setString(_keyHistory, jsonEncode(migrated));
  }

  Map<String, dynamic> _normalizeDayMap(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      final food = raw['food'];
      final water = raw['waterMl'];
      return {
        'food': food is List ? food : <Map<String, dynamic>>[],
        'waterMl': water is num ? water.toInt() : 0,
      };
    }
    return {
      'food': <Map<String, dynamic>>[],
      'waterMl': 0,
    };
  }

  UserProfile loadProfile(UserProfile fallback) {
    final raw = _prefs.getString(_keyProfile);
    if (raw == null || raw.isEmpty) {
      return fallback;
    }

    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      return UserProfile.fromJson(data);
    } catch (_) {
      return fallback;
    }
  }

  Future<void> saveProfile(UserProfile profile) async {
    await _prefs.setString(_keyProfile, jsonEncode(profile.toJson()));
  }

  bool isOnboardingComplete() {
    return _prefs.getBool(_keyOnboardingDone) ?? false;
  }

  Future<void> saveOnboardingComplete(bool isComplete) async {
    await _prefs.setBool(_keyOnboardingDone, isComplete);
  }

  bool isAuthBypassed() {
    return _prefs.getBool(_keyAuthBypass) ?? false;
  }

  Future<void> saveAuthBypass(bool bypassed) async {
    await _prefs.setBool(_keyAuthBypass, bypassed);
  }

  Future<String> getOrCreateDeviceId() async {
    final existing = _prefs.getString(_keyDeviceId);
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }

    final generated =
        'cut_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(1 << 20)}';
    await _prefs.setString(_keyDeviceId, generated);
    return generated;
  }

  String _todayStr() {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }
}
