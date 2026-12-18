// lib/services/storage_service.dart

import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/cloud_data.dart';
import '../models/food.dart';
import '../models/food_entry.dart';
import '../models/user_profile.dart';
import '../models/workout.dart';
import '../models/workout_log.dart';
import '../utils/day_key.dart';

/// Local storage. This is the source of truth; the cloud is a backup of it.
///
/// Changes are remembered as "unsynced" until they have been uploaded, so a
/// download never overwrites something the user logged while offline.
class StorageService {
  static const _keyHistory = 'cutHistoryByDate';
  static const _keyProfile = 'cutProfile';
  static const _keyOnboardingDone = 'cutOnboardingDone';
  static const _keyAuthBypass = 'cutAuthBypass';
  static const _keyOwner = 'cutDataOwner';
  static const _keyUnsyncedDays = 'cutUnsyncedDays';
  static const _keyUnsyncedProfile = 'cutUnsyncedProfile';
  static const _keyFoods = 'cutUserFoods';
  static const _keyUnsyncedFoods = 'cutUnsyncedFoods';
  static const _keyRoutine = 'cutWorkoutRoutine';
  static const _keySessions = 'cutWorkoutSessions';

  // Written by the first app versions; only read to migrate.
  static const _keyLegacyLog = 'cutLog';
  static const _keyLegacyDate = 'cutDate';

  final SharedPreferences _prefs;

  StorageService(this._prefs);

  // ── Days ──────────────────────────────────────────────────────────────────

  List<FoodEntry> loadFoodForDate(String day) => loadEntriesForDates([day]);

  List<FoodEntry> loadEntriesForDates(List<String> days) {
    final history = _loadHistory();
    return days
        .expand((day) => _normalizeDay(history[day])['food'] as List)
        .whereType<Map<dynamic, dynamic>>()
        .map((e) => FoodEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  int loadWaterMlForDate(String day) =>
      _normalizeDay(_loadHistory()[day])['waterMl'] as int;

  Future<void> saveFoodForDate(String day, List<FoodEntry> entries) =>
      _updateDay(day, 'food', entries.map((e) => e.toJson()).toList());

  Future<void> saveWaterMlForDate(String day, int waterMl) =>
      _updateDay(day, 'waterMl', max(0, waterMl));

  Future<void> _updateDay(String day, String field, Object value) async {
    final history = _loadHistory();
    final unsynced = unsyncedDays()..add(day);
    history[day] = _normalizeDay(history[day])..[field] = value;
    await Future.wait([
      _saveHistory(history),
      _saveUnsyncedDays(unsynced),
    ]);
  }

  Map<String, dynamic> _loadHistory() {
    _migrateLegacyIfNeeded();
    try {
      final decoded = jsonDecode(_prefs.getString(_keyHistory) ?? '{}');
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      // Unreadable history: start over below.
    }
    return <String, dynamic>{};
  }

  Future<void> _saveHistory(Map<String, dynamic> history) =>
      _prefs.setString(_keyHistory, jsonEncode(history));

  void _migrateLegacyIfNeeded() {
    if (_prefs.containsKey(_keyHistory)) return;

    final history = <String, dynamic>{};
    try {
      final log = jsonDecode(_prefs.getString(_keyLegacyLog) ?? '[]');
      if (log is List && log.isNotEmpty) {
        final day = _prefs.getString(_keyLegacyDate) ?? dayKey(DateTime.now());
        history[day] = {'food': log, 'waterMl': 0};
      }
    } catch (_) {
      // Nothing usable to migrate.
    }
    _prefs.setString(_keyHistory, jsonEncode(history));
  }

  static Map<String, dynamic> _normalizeDay(dynamic raw) {
    final food = raw is Map ? raw['food'] : null;
    final water = raw is Map ? raw['waterMl'] : null;
    return {
      'food': food is List ? food : <dynamic>[],
      'waterMl': water is num ? water.toInt() : 0,
    };
  }

  // ── User's own foods ──────────────────────────────────────────────────────

  /// Newest first. Deleted foods stay in storage, marked as deleted, so that
  /// the deletion reaches the user's other devices.
  List<Food> loadUserFoods() {
    final foods = <Food>[];
    for (final MapEntry(key: id, value: json) in _loadFoods().entries) {
      if (json['deleted'] == true) continue;
      try {
        foods.add(Food.fromJson(json, id: id));
      } catch (_) {
        // Skip an unreadable food and keep the rest.
      }
    }
    return foods.reversed.toList();
  }

  Future<void> saveUserFood(Food food) =>
      _writeFood(food.id!, {...food.toJson(), 'deleted': false});

  Future<void> deleteUserFood(String id) =>
      _writeFood(id, {...?_loadFoods()[id], 'deleted': true});

  Future<void> _writeFood(String id, Map<String, dynamic> json) async {
    final foods = _loadFoods()..remove(id);
    foods[id] = json;
    await Future.wait([
      _saveFoods(foods),
      _prefs.setStringList(_keyUnsyncedFoods, {..._unsyncedFoods, id}.toList()),
    ]);
  }

  Map<String, Map<String, dynamic>> _loadFoods() {
    try {
      final decoded = jsonDecode(_prefs.getString(_keyFoods) ?? '{}') as Map;
      return {
        for (final MapEntry(:key, :value) in decoded.entries)
          key as String: value as Map<String, dynamic>,
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveFoods(Map<String, Map<String, dynamic>> foods) =>
      _prefs.setString(_keyFoods, jsonEncode(foods));

  Set<String> get _unsyncedFoods =>
      (_prefs.getStringList(_keyUnsyncedFoods) ?? const []).toSet();

  // ── Workout routine ───────────────────────────────────────────────────────

  /// Kept on this device only, for now.
  WorkoutRoutine? loadRoutine() {
    final raw = _prefs.getString(_keyRoutine);
    if (raw == null || raw.isEmpty) return null;
    try {
      return WorkoutRoutine.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveRoutine(WorkoutRoutine? routine) => routine == null
      ? _prefs.remove(_keyRoutine)
      : _prefs.setString(_keyRoutine, jsonEncode(routine.toJson()));

  // ── Workout history ───────────────────────────────────────────────────────

  /// Newest first. Kept on this device only, for now.
  List<WorkoutSession> loadSessions() {
    final sessions = <WorkoutSession>[];
    try {
      final decoded = jsonDecode(_prefs.getString(_keySessions) ?? '[]');
      for (final json in decoded as List<dynamic>) {
        try {
          sessions.add(
              WorkoutSession.fromJson(Map<String, dynamic>.from(json as Map)));
        } catch (_) {
          // Skip an unreadable session and keep the rest.
        }
      }
    } catch (_) {
      // Unreadable history: start over.
    }
    return sessions..sort((a, b) => b.id.compareTo(a.id));
  }

  Future<void> saveSessions(List<WorkoutSession> sessions) => _prefs.setString(
      _keySessions, jsonEncode([for (final s in sessions) s.toJson()]));

  // ── Profile and flags ─────────────────────────────────────────────────────

  bool get hasProfile => _prefs.containsKey(_keyProfile);

  UserProfile loadProfile(UserProfile fallback) {
    final raw = _prefs.getString(_keyProfile);
    if (raw == null || raw.isEmpty) return fallback;

    try {
      return UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return fallback;
    }
  }

  Future<void> saveProfile(UserProfile profile) => _writeProfile(profile, true);

  Future<void> _writeProfile(UserProfile profile, bool unsynced) async {
    await Future.wait([
      _prefs.setString(_keyProfile, jsonEncode(profile.toJson())),
      _prefs.setBool(_keyUnsyncedProfile, unsynced),
    ]);
  }

  bool isOnboardingComplete() => _prefs.getBool(_keyOnboardingDone) ?? false;

  Future<void> saveOnboardingComplete(bool isComplete) =>
      _prefs.setBool(_keyOnboardingDone, isComplete);

  bool isAuthBypassed() => _prefs.getBool(_keyAuthBypass) ?? false;

  Future<void> saveAuthBypass(bool bypassed) =>
      _prefs.setBool(_keyAuthBypass, bypassed);

  // ── Account ───────────────────────────────────────────────────────────────

  /// Account the local data belongs to, or null for a guest.
  String? get owner => _prefs.getString(_keyOwner);

  Future<void> saveOwner(String userId) => _prefs.setString(_keyOwner, userId);

  /// Removes everything belonging to the current user from this device.
  Future<void> clearUserData() async {
    await Future.wait([
      _prefs.remove(_keyOwner),
      _prefs.remove(_keyProfile),
      _prefs.remove(_keyFoods),
      _prefs.remove(_keyRoutine),
      _prefs.remove(_keySessions),
      _prefs.remove(_keyUnsyncedFoods),
      _prefs.remove(_keyLegacyLog),
      _prefs.remove(_keyLegacyDate),
      _prefs.setString(_keyHistory, '{}'),
      _prefs.setBool(_keyUnsyncedProfile, false),
      _saveUnsyncedDays({}),
    ]);
  }

  // ── Sync ──────────────────────────────────────────────────────────────────

  /// Days not uploaded yet. Data from before this was tracked counts as
  /// unsynced, so that existing history gets backed up too.
  Set<String> unsyncedDays() =>
      (_prefs.getStringList(_keyUnsyncedDays) ?? _loadHistory().keys).toSet();

  bool get isProfileUnsynced => _prefs.getBool(_keyUnsyncedProfile) ?? false;

  bool get hasUnsyncedChanges =>
      isProfileUnsynced ||
      _unsyncedFoods.isNotEmpty ||
      unsyncedDays().isNotEmpty;

  Future<void> _saveUnsyncedDays(Set<String> days) =>
      _prefs.setStringList(_keyUnsyncedDays, days.toList());

  Map<String, Map<String, dynamic>> loadUnsyncedDays() {
    final history = _loadHistory();
    return {
      for (final day in unsyncedDays()) day: _normalizeDay(history[day]),
    };
  }

  Map<String, Map<String, dynamic>> loadUnsyncedFoods() {
    final foods = _loadFoods();
    return {
      for (final id in _unsyncedFoods)
        if (foods[id] != null) id: foods[id]!,
    };
  }

  /// Marks an upload as done, except for anything edited while it was running.
  Future<void> markSynced({
    required Map<String, Map<String, dynamic>> days,
    Map<String, Map<String, dynamic>> foods = const {},
    UserProfile? profile,
  }) async {
    final currentFoods = _loadFoods();
    final unsyncedFoods = _unsyncedFoods
      ..removeWhere(
          (id) => jsonEncode(foods[id]) == jsonEncode(currentFoods[id]));
    final history = _loadHistory();
    final unsynced = unsyncedDays()
      ..removeWhere((day) =>
          days.containsKey(day) &&
          jsonEncode(days[day]) == jsonEncode(_normalizeDay(history[day])));
    final profileSynced = profile != null &&
        jsonEncode(profile.toJson()) == _prefs.getString(_keyProfile);

    await Future.wait([
      _saveUnsyncedDays(unsynced),
      _prefs.setStringList(_keyUnsyncedFoods, unsyncedFoods.toList()),
      if (profileSynced) _prefs.setBool(_keyUnsyncedProfile, false),
    ]);
  }

  /// Brings downloaded data into local storage.
  ///
  /// Unsynced local days win over the cloud. When [adopting] guest data into
  /// an account, days found in both are combined instead, and the account's
  /// profile wins.
  Future<void> mergeCloud(CloudData cloud, {required bool adopting}) async {
    final history = _loadHistory();
    final unsynced = unsyncedDays();

    for (final MapEntry(key: day, value: remote) in cloud.days.entries) {
      if (!history.containsKey(day) || !unsynced.contains(day)) {
        history[day] = _normalizeDay(remote);
      } else if (adopting) {
        history[day] = _combineDays(remote, history[day]);
      }
    }

    final legacyDay = cloud.legacyDay;
    if (legacyDay != null &&
        cloud.legacyLog.isNotEmpty &&
        !cloud.days.containsKey(legacyDay) &&
        !history.containsKey(legacyDay)) {
      history[legacyDay] = _normalizeDay({'food': cloud.legacyLog});
      unsynced.add(legacyDay);
    }

    final unsyncedFoods = _unsyncedFoods;
    final foods = _loadFoods();
    for (final MapEntry(key: id, value: food) in cloud.foods.entries) {
      if (!unsyncedFoods.contains(id)) foods[id] = food;
    }

    final profile = cloud.profile;
    await Future.wait([
      _saveFoods(foods),
      _saveHistory(history),
      _saveUnsyncedDays(unsynced),
      if (profile != null && (adopting || !isProfileUnsynced))
        _writeProfile(profile, false)
      else if (profile == null && hasProfile)
        _prefs.setBool(_keyUnsyncedProfile, true),
    ]);
  }

  static Map<String, dynamic> _combineDays(dynamic remote, dynamic local) {
    final a = _normalizeDay(remote);
    final b = _normalizeDay(local);
    final remoteFood = a['food'] as List;
    final remoteIds = {
      for (final entry in remoteFood.whereType<Map>()) entry['id'],
    };
    return {
      'food': [
        ...remoteFood,
        ...(b['food'] as List)
            .whereType<Map>()
            .where((entry) => !remoteIds.contains(entry['id'])),
      ],
      'waterMl': max(a['waterMl'] as int, b['waterMl'] as int),
    };
  }
}
