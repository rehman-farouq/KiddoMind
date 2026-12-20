import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:kids_learning_app/core/daily_plan.dart';
import 'package:kids_learning_app/model/sticker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProgressProvider extends ChangeNotifier {
  static const _kStars = 'progress_stars';
  static const _kStreak = 'progress_streak';
  static const _kBestStreak = 'progress_best_streak';
  static const _kLastOpen = 'progress_last_open';
  static const _kCompleted = 'progress_completed';
  static const _kBestPrefix = 'progress_best_';
  static const _kViewedPrefix = 'progress_viewed_';
  static const _kDailyDone = 'progress_daily_done';
  static const _kStickers = 'progress_stickers';
  static const _kClaimed = 'progress_streak_claimed';
  static const _kRescueStreak = 'progress_rescue_streak';
  static const _kRescueDay = 'progress_rescue_day';
  static const _kBonusDay = 'progress_bonus_day';
  static const _kBonusCount = 'progress_bonus_count';
  static const _kDiary = 'progress_diary';
  static const _kAnimalDay = 'progress_animal_day';
  static const _kGameBonusDay = 'progress_game_bonus_day';
  static const _kBonusFriendDay = 'progress_bonus_friend_day';

  /// Extra stars for finishing the "game of the day".
  static const int gameOfDayBonus = 2;

  /// A sticker for every this-many animal friends in the diary.
  static const int diaryPerSticker = 5;

  /// Free stickers a child can get per day by watching a video.
  static const int maxBonusStickersPerDay = 3;

  /// Streak lengths that unlock a free sticker.
  static const List<int> streakMilestones = [3, 7, 14, 30];

  /// Every this-many stars the child also gets a sticker.
  static const int starsPerSticker = 10;

  static const int completeAtPercent = 70;

  int _stars = 0;
  int _streak = 0;
  int _bestStreak = 0;
  String? _lastOpen;
  final Set<String> _completed = {};
  final Map<String, int> _bestPercent = {};
  final Map<String, Set<int>> _viewed = {};
  bool _loaded = false;

  String? _dailyDone;
  final Set<String> _stickers = {};
  final Set<int> _claimedMilestones = {};
  final List<StickerReveal> _pendingReveals = [];
  final Random _rng = Random();

  final Map<String, String> _diary = {}; // animal name -> date collected
  String? _animalDay;
  String? _gameBonusDay;
  String? _bonusFriendDay;

  int _rescueStreak = 0;
  String? _rescueDay;
  String? _bonusDay;
  int _bonusCount = 0;

  ProgressProvider() {
    _load();
  }

  bool get loaded => _loaded;
  int get stars => _stars;
  int get streak => _streak;
  int get bestStreak => _bestStreak;
  int get completedCount => _completed.length;

  String get todayKey => _dayKey(DateTime.now());
  bool get dailyDoneToday => _dailyDone == todayKey;

  int get stickerCount => _stickers.length;
  bool hasSticker(String id) => _stickers.contains(id);

  bool get hasPendingReveals => _pendingReveals.isNotEmpty;

  int get diaryCount => _diary.length;
  bool hasDiary(String name) => _diary.containsKey(name);
  String? diaryDate(String name) => _diary[name];
  bool get todayAnimalDone => _animalDay == todayKey;
  bool get todayGameDone => _gameBonusDay == todayKey;

  /// One bonus animal friend per day (after a rewarded video).
  bool get bonusFriendAvailable => _bonusFriendDay != todayKey;

  /// A streak that was lost yesterday can be rescued (today only).
  bool get canRescueStreak => _rescueDay == todayKey && _rescueStreak > 0;
  int get rescuableStreak => _rescueStreak;

  int get bonusStickersLeft {
    final used = _bonusDay == todayKey ? _bonusCount : 0;
    return (maxBonusStickersPerDay - used).clamp(0, maxBonusStickersPerDay);
  }

  /// Returns (and clears) stickers that were unlocked but not yet shown.
  List<StickerReveal> takePendingReveals() {
    final list = List<StickerReveal>.from(_pendingReveals);
    _pendingReveals.clear();
    return list;
  }

  int? get nextMilestone {
    for (final m in streakMilestones) {
      if (m > _streak) return m;
    }
    return null;
  }

  bool isCompleted(String moduleId) => _completed.contains(moduleId);
  int bestPercent(String moduleId) => _bestPercent[moduleId] ?? 0;
  int viewedCount(String moduleId) => _viewed[moduleId]?.length ?? 0;

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _stars = prefs.getInt(_kStars) ?? 0;
      _streak = prefs.getInt(_kStreak) ?? 0;
      _bestStreak = prefs.getInt(_kBestStreak) ?? 0;
      _lastOpen = prefs.getString(_kLastOpen);
      _completed
        ..clear()
        ..addAll(prefs.getStringList(_kCompleted) ?? const <String>[]);
      _dailyDone = prefs.getString(_kDailyDone);
      _rescueStreak = prefs.getInt(_kRescueStreak) ?? 0;
      _rescueDay = prefs.getString(_kRescueDay);
      _bonusDay = prefs.getString(_kBonusDay);
      _bonusCount = prefs.getInt(_kBonusCount) ?? 0;
      _animalDay = prefs.getString(_kAnimalDay);
      _gameBonusDay = prefs.getString(_kGameBonusDay);
      _bonusFriendDay = prefs.getString(_kBonusFriendDay);
      try {
        final raw = prefs.getString(_kDiary);
        if (raw != null) {
          final map = jsonDecode(raw) as Map<String, dynamic>;
          _diary
            ..clear()
            ..addAll(map.map((k, v) => MapEntry(k, v.toString())));
        }
      } catch (_) {}
      _stickers
        ..clear()
        ..addAll(prefs.getStringList(_kStickers) ?? const <String>[]);
      _claimedMilestones
        ..clear()
        ..addAll((prefs.getStringList(_kClaimed) ?? const <String>[])
            .map(int.tryParse)
            .whereType<int>());

      for (final key in prefs.getKeys()) {
        if (key.startsWith(_kBestPrefix)) {
          _bestPercent[key.substring(_kBestPrefix.length)] =
              prefs.getInt(key) ?? 0;
        } else if (key.startsWith(_kViewedPrefix)) {
          final list = prefs.getStringList(key) ?? const <String>[];
          _viewed[key.substring(_kViewedPrefix.length)] =
              list.map(int.tryParse).whereType<int>().toSet();
        }
      }

      await _registerOpen(prefs);
    } catch (e) {
      debugPrint('ProgressProvider load failed: $e');
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _registerOpen(SharedPreferences prefs) async {
    final now = DateTime.now();
    final today = _dayKey(now);
    if (_lastOpen == today) return;

    if (_lastOpen != null && _daysBetween(_lastOpen!, now) == 1) {
      _streak += 1;
    } else {
      if (_lastOpen != null && _daysBetween(_lastOpen!, now) == 2 && _streak >= 2) {
        // Missed exactly one day: offer a rescue (rewarded video).
        _rescueStreak = _streak;
        _rescueDay = today;
        await prefs.setInt(_kRescueStreak, _rescueStreak);
        await prefs.setString(_kRescueDay, today);
      }
      _streak = 1;
    }
    if (_streak > _bestStreak) _bestStreak = _streak;
    _lastOpen = today;

    await prefs.setInt(_kStreak, _streak);
    await prefs.setInt(_kBestStreak, _bestStreak);
    await prefs.setString(_kLastOpen, today);
    await _checkStreakMilestone(prefs);
  }

  Future<void> _checkStreakMilestone(SharedPreferences prefs) async {
    if (!streakMilestones.contains(_streak)) return;
    if (!_claimedMilestones.add(_streak)) return;
    await prefs.setStringList(
      _kClaimed,
      _claimedMilestones.map((e) => e.toString()).toList(),
    );
    await _grantSticker(prefs, '$_streak day streak! 🔥');
  }

  Future<Sticker?> _grantSticker(SharedPreferences prefs, String reason) async {
    final locked =
        StickerCatalog.all.where((s) => !_stickers.contains(s.id)).toList();
    if (locked.isEmpty) return null;
    final sticker = locked[_rng.nextInt(locked.length)];
    _stickers.add(sticker.id);
    _pendingReveals.add(StickerReveal(sticker, reason));
    await prefs.setStringList(_kStickers, _stickers.toList());
    return sticker;
  }

  /// Puts today's animal friend in the diary. Rewards 1 star (once a day) and
  /// a sticker for every [diaryPerSticker] friends. Returns stars earned.
  Future<int> collectTodayAnimal(String name) async {
    if (todayAnimalDone) return 0;
    final prefs = await SharedPreferences.getInstance();
    _animalDay = todayKey;
    await prefs.setString(_kAnimalDay, todayKey);

    final isNew = !_diary.containsKey(name);
    if (isNew) {
      _diary[name] = todayKey;
      await prefs.setString(_kDiary, jsonEncode(_diary));
      if (_diary.length % diaryPerSticker == 0) {
        await _grantSticker(prefs, '${_diary.length} animal friends! 📔');
      }
    }
    await addStars(1);
    notifyListeners();
    return 1;
  }

  /// Adds [name] to the diary as a bonus friend (once a day, after a video).
  Future<bool> collectBonusFriend(String name) async {
    if (!bonusFriendAvailable || _diary.containsKey(name)) return false;
    final prefs = await SharedPreferences.getInstance();
    _bonusFriendDay = todayKey;
    await prefs.setString(_kBonusFriendDay, todayKey);
    _diary[name] = todayKey;
    await prefs.setString(_kDiary, jsonEncode(_diary));
    if (_diary.length % diaryPerSticker == 0) {
      await _grantSticker(prefs, '${_diary.length} animal friends! 📔');
    }
    notifyListeners();
    return true;
  }

  /// Bonus stars when [gameId] is today's "game of the day" (once a day).
  Future<int> claimTodayGameBonus(String gameId) async {
    if (todayGameDone) return 0;
    if (DailyPlan.gameFor(DateTime.now()).id != gameId) return 0;
    final prefs = await SharedPreferences.getInstance();
    _gameBonusDay = todayKey;
    await prefs.setString(_kGameBonusDay, todayKey);
    await addStars(gameOfDayBonus);
    notifyListeners();
    return gameOfDayBonus;
  }

  /// Restores the streak lost yesterday (after a rewarded video).
  Future<void> rescueStreak() async {
    if (!canRescueStreak) return;
    final prefs = await SharedPreferences.getInstance();
    _streak = _rescueStreak + 1;
    if (_streak > _bestStreak) _bestStreak = _streak;
    _rescueStreak = 0;
    _rescueDay = null;
    await prefs.setInt(_kStreak, _streak);
    await prefs.setInt(_kBestStreak, _bestStreak);
    await prefs.remove(_kRescueStreak);
    await prefs.remove(_kRescueDay);
    await _checkStreakMilestone(prefs);
    notifyListeners();
  }

  /// Gives one bonus sticker (after a rewarded video). Returns false if the
  /// daily limit is reached or the album is already complete.
  Future<bool> grantBonusSticker() async {
    if (bonusStickersLeft <= 0 || _stickers.length >= StickerCatalog.total) {
      return false;
    }
    final prefs = await SharedPreferences.getInstance();
    if (_bonusDay != todayKey) {
      _bonusDay = todayKey;
      _bonusCount = 0;
    }
    _bonusCount++;
    await prefs.setString(_kBonusDay, _bonusDay!);
    await prefs.setInt(_kBonusCount, _bonusCount);
    final s = await _grantSticker(prefs, 'Bonus sticker for watching a video 📺');
    notifyListeners();
    return s != null;
  }

  /// Adds stars. Every [starsPerSticker] stars a sticker is unlocked.
  Future<void> addStars(int n) async {
    if (n <= 0) return;
    final prefs = await SharedPreferences.getInstance();
    final before = _stars ~/ starsPerSticker;
    _stars += n;
    await prefs.setInt(_kStars, _stars);
    if (_stars ~/ starsPerSticker > before) {
      await _grantSticker(prefs, '$starsPerSticker stars collected! ⭐');
    }
    notifyListeners();
  }

  /// Call when a Daily Challenge run finishes. Rewards (stars + one sticker)
  /// are given only for the first run of the day. Returns stars earned.
  Future<int> completeDaily(int score, int total) async {
    if (dailyDoneToday || total <= 0) return 0;
    final prefs = await SharedPreferences.getInstance();
    _dailyDone = todayKey;
    await prefs.setString(_kDailyDone, todayKey);

    final percent = ((score / total) * 100).round();
    final earned = 1 + (percent >= 90 ? 3 : percent >= 60 ? 2 : percent >= 30 ? 1 : 0);

    await _grantSticker(prefs, 'Daily Challenge chest 🎁');
    await addStars(earned);
    notifyListeners();
    return earned;
  }

  String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  int _daysBetween(String lastKey, DateTime now) {
    final parts = lastKey.split('-');
    if (parts.length != 3) return 99;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return 99;
    final last = DateTime.utc(y, m, d);
    final today = DateTime.utc(now.year, now.month, now.day);
    return today.difference(last).inDays;
  }

  Future<void> markViewed(String moduleId, int index, int total) async {
    final set = _viewed.putIfAbsent(moduleId, () => <int>{});
    if (!set.add(index)) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      '$_kViewedPrefix$moduleId',
      set.map((e) => e.toString()).toList(),
    );

    if (set.length >= total && total > 0) {
      await _complete(moduleId, prefs);
    }
  }

  Future<int> recordQuiz(String moduleId, int score, int maxScore) async {
    if (maxScore <= 0) return 0;
    final percent = ((score / maxScore) * 100).round().clamp(0, 100);
    final earned = percent >= 90
        ? 3
        : percent >= 60
            ? 2
            : percent >= 30
                ? 1
                : 0;

    final prefs = await SharedPreferences.getInstance();
    await addStars(earned);

    if (percent > (_bestPercent[moduleId] ?? 0)) {
      _bestPercent[moduleId] = percent;
      await prefs.setInt('$_kBestPrefix$moduleId', percent);
    }
    if (percent >= completeAtPercent) {
      await _complete(moduleId, prefs);
    }
    notifyListeners();
    return earned;
  }

  Future<void> _complete(String moduleId, SharedPreferences prefs) async {
    if (_completed.add(moduleId)) {
      await prefs.setStringList(_kCompleted, _completed.toList());
      notifyListeners();
    }
  }
}
