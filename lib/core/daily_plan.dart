import 'package:flutter/material.dart';
import 'package:kids_learning_app/utils/route/route_constant.dart';

class WeekTheme {
  final String id;
  final String emoji;
  final String title;
  final String subtitle;
  final Color color;
  const WeekTheme(this.id, this.emoji, this.title, this.subtitle, this.color);
}

class TodayGame {
  final String id;
  final String emoji;
  final String name;
  final String route;
  const TodayGame(this.id, this.emoji, this.name, this.route);
}

/// Everything that changes by itself: the weekly theme and the game of the
/// day. It depends only on the date, so no server or new content is needed.
class DailyPlan {
  static const List<WeekTheme> themes = [
    WeekTheme('animals', '🐾', 'Animal Week', 'Extra animal fun this week!',
        Color(0xFFFF8A65)),
    WeekTheme('fruits', '🍎', 'Fruit & Veggie Week',
        'Yummy questions this week!', Color(0xFF66BB6A)),
    WeekTheme('birds', '🐦', 'Bird Week', 'Tweet tweet! Birds this week!',
        Color(0xFF42A5F5)),
    WeekTheme('space', '🪐', 'Space Week', 'Planets and stars this week!',
        Color(0xFF7E57C2)),
    WeekTheme('body', '🧍', 'My Body Week', 'Learn about your body this week!',
        Color(0xFFEC407A)),
    WeekTheme('alphabet', '🔤', 'ABC Week', 'Letters everywhere this week!',
        Color(0xFFFFA726)),
    WeekTheme('numbers', '🔢', 'Number Week', 'Count with us this week!',
        Color(0xFF26A69A)),
  ];

  static const List<TodayGame> games = [
    TodayGame('memory', '🃏', 'Memory Match', AllRoutesConstant.memoryRoute),
    TodayGame('sound', '🔊', 'Guess the Sound', AllRoutesConstant.soundGuessRoute),
    TodayGame('shadow', '🌑', 'Shadow Match', AllRoutesConstant.shadowRoute),
    TodayGame('odd', '🔍', 'Odd One Out', AllRoutesConstant.oddRoute),
  ];

  /// Days since 1 Jan 1970 (same number all day long).
  static int dayNumber(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(1970)).inDays;

  /// Weeks start on Monday.
  static WeekTheme themeFor(DateTime d) {
    final week = (dayNumber(d) + 3) ~/ 7;
    return themes[week % themes.length];
  }

  static TodayGame gameFor(DateTime d) => games[dayNumber(d) % games.length];
}
