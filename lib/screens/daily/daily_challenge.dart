import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:kids_learning_app/core/ad_service.dart';
import 'package:kids_learning_app/core/audio_service.dart';
import 'package:kids_learning_app/core/daily_plan.dart';
import 'package:kids_learning_app/core/progress_provider.dart';
import 'package:kids_learning_app/utils/constant/constants.dart';
import 'package:kids_learning_app/widgets/ad_banner.dart';
import 'package:kids_learning_app/widgets/game_result_dialog.dart';
import 'package:kids_learning_app/widgets/learn/module_widgets.dart';
import 'package:provider/provider.dart';

class DailyQuestion {
  final String prompt;
  final String? image;
  final String emoji;
  final List<String> options;
  final int answer;

  const DailyQuestion({
    required this.prompt,
    required this.options,
    required this.answer,
    required this.emoji,
    this.image,
  });
}

/// Builds the same 5 questions for everyone on a given day, using only the
/// content that is already in the app.
class DailyChallengeBuilder {
  static const int count = 5;

  static List<DailyQuestion> build(DateTime date) {
    final seed = date.year * 10000 + date.month * 100 + date.day;
    final rnd = Random(seed);
    final theme = DailyPlan.themeFor(date);

    final makers = <String, DailyQuestion Function(Random)>{
      'animals': _animal,
      'birds': _bird,
      'fruits': _fruit,
      'space': _planet,
      'body': _body,
      'alphabet': _letter,
      'numbers': _counting,
    };

    // 2 questions from this week's theme (different from each other) ...
    final questions = <DailyQuestion>[];
    final seen = <String>{};
    final themed = makers[theme.id]!;
    for (var i = 0; i < 2; i++) {
      DailyQuestion q;
      var tries = 0;
      do {
        q = themed(Random(rnd.nextInt(1 << 30)));
        tries++;
      } while (seen.contains('${q.prompt}|${q.options[q.answer]}') && tries < 12);
      seen.add('${q.prompt}|${q.options[q.answer]}');
      questions.add(q);
    }

    // ... and the rest from other topics, so the day still feels varied.
    final others = makers.keys.where((k) => k != theme.id).toList()..shuffle(rnd);
    for (final k in others.take(count - questions.length)) {
      questions.add(makers[k]!(Random(rnd.nextInt(1 << 30))));
    }
    questions.shuffle(rnd);
    return questions;
  }

  static DailyQuestion _choice<T>({
    required Random r,
    required List<T> pool,
    required String Function(T) name,
    required String Function(T) image,
    required String Function(T) prompt,
    required String emoji,
  }) {
    final correct = pool[r.nextInt(pool.length)];
    final correctName = name(correct);
    final others = pool.map(name).where((n) => n != correctName).toSet().toList()
      ..shuffle(r);
    final options = <String>[correctName, ...others.take(3)]..shuffle(r);
    return DailyQuestion(
      prompt: prompt(correct),
      image: image(correct),
      options: options,
      answer: options.indexOf(correctName),
      emoji: emoji,
    );
  }

  static DailyQuestion _animal(Random r) => _choice(
        r: r,
        pool: AppConstants.animals,
        name: (a) => a.name,
        image: (a) => a.svgAsset,
        prompt: (_) => 'Which animal is this?',
        emoji: '🐘',
      );

  static DailyQuestion _bird(Random r) => _choice(
        r: r,
        pool: AppConstants.birds,
        name: (b) => b.name,
        image: (b) => b.jpgAsset,
        prompt: (_) => 'Which bird is this?',
        emoji: '🐦',
      );

  static DailyQuestion _fruit(Random r) => _choice(
        r: r,
        pool: AppConstants.Fruits,
        name: (f) => f.name,
        image: (f) => f.svgAsset,
        prompt: (f) => f.isfruit ? 'Which fruit is this?' : 'Which vegetable is this?',
        emoji: '🍎',
      );

  static DailyQuestion _planet(Random r) => _choice(
        r: r,
        pool: AppConstants.planets,
        name: (p) => p.name,
        image: (p) => p.svgAsset,
        prompt: (_) => 'Which planet is this?',
        emoji: '🪐',
      );

  static DailyQuestion _body(Random r) => _choice(
        r: r,
        pool: AppConstants.candidates,
        name: (n) => n,
        image: (n) => 'assets/images/body/$n.svg',
        prompt: (_) => 'Which body part is this?',
        emoji: '🧍',
      );

  static DailyQuestion _letter(Random r) => _choice(
        r: r,
        pool: AppConstants.alphabetItems,
        name: (i) => i.title,
        image: (i) => i.iconAsset,
        prompt: (i) => 'Which letter is for ${i.description}?',
        emoji: '🔤',
      );

  static DailyQuestion _counting(Random r) {
    final q = AppConstants.ques[r.nextInt(AppConstants.ques.length)];
    return DailyQuestion(
      prompt: q.question,
      image: q.image,
      options: q.options,
      answer: q.answer,
      emoji: '🔢',
    );
  }
}

class DailyChallengePage extends StatefulWidget {
  const DailyChallengePage({super.key});

  @override
  State<DailyChallengePage> createState() => _DailyChallengePageState();
}

class _DailyChallengePageState extends State<DailyChallengePage> {
  late final List<DailyQuestion> _questions;
  int _index = 0;
  int _score = 0;
  int _selected = -1;
  bool _locked = false;
  bool _practice = false;

  @override
  void initState() {
    super.initState();
    _questions = DailyChallengeBuilder.build(DateTime.now());
    _practice = context.read<ProgressProvider>().dailyDoneToday;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _speakPrompt();
    });
  }

  @override
  void dispose() {
    AppAudio.instance.stop();
    super.dispose();
  }

  DailyQuestion get _q => _questions[_index];

  void _speakPrompt() => AppAudio.instance.speak(_q.prompt);

  Future<void> _answer(int i) async {
    if (_locked) return;
    setState(() {
      _selected = i;
      _locked = true;
    });
    final ok = i == _q.answer;
    if (ok) _score++;
    AppAudio.instance.speak(
      ok ? 'Correct! Great job!' : 'Oops! It is ${_q.options[_q.answer]}',
      rate: 0.55,
      pitch: 1.3,
    );
    await Future.delayed(const Duration(milliseconds: 1700));
    if (!mounted) return;
    if (_index + 1 >= _questions.length) {
      await _finish();
    } else {
      setState(() {
        _index++;
        _selected = -1;
        _locked = false;
      });
      _speakPrompt();
    }
  }

  Future<void> _finish() async {
    final progress = context.read<ProgressProvider>();
    final earned = await progress.completeDaily(_score, _questions.length);
    if (!mounted) return;
    await AdService.instance.interstitialThenContinue();
    if (!mounted) return;
    final percent = (_score * 100 / _questions.length).round();
    final stars = percent >= 90 ? 3 : percent >= 60 ? 2 : percent >= 30 ? 1 : 0;
    await showGameResult(
      context,
      title: _score == _questions.length ? 'Perfect! 🌟' : 'Challenge complete!',
      message: 'You got $_score out of ${_questions.length}',
      stars: stars,
      doubleStars: earned,
      bonusText: earned > 0
          ? '+$earned ⭐ earned today! Come back tomorrow for a new challenge.'
          : 'Practice round. Rewards come once a day, so come back tomorrow!',
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _q;
    return Scaffold(
      backgroundColor: const Color(0xFFFFF3E0),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFF6B6B),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          '🎯 Daily Challenge',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20.sp,
          ),
        ),
      ),
      bottomNavigationBar: const AdBanner(),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(14.w),
          child: Column(
            children: [
              Row(
                children: List.generate(_questions.length, (i) {
                  final done = i < _index;
                  final current = i == _index;
                  return Expanded(
                    child: Container(
                      height: 8.h,
                      margin: EdgeInsets.symmetric(horizontal: 3.w),
                      decoration: BoxDecoration(
                        color: done
                            ? Colors.green
                            : current
                                ? const Color(0xFFFF8E53)
                                : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(6.r),
                      ),
                    ),
                  );
                }),
              ),
              Padding(
                padding: EdgeInsets.only(top: 6.h),
                child: Text(
                  '${DailyPlan.themeFor(DateTime.now()).emoji} ${DailyPlan.themeFor(DateTime.now()).title}',
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade800,
                  ),
                ),
              ),
              if (_practice)
                Padding(
                  padding: EdgeInsets.only(top: 8.h),
                  child: Text(
                    "Practice mode: today's reward is already collected ✅",
                    style: TextStyle(fontSize: 12.sp, color: Colors.grey.shade700),
                  ),
                ),
              SizedBox(height: 10.h),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(14.w),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24.r),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.orange.withValues(alpha: 0.25),
                              blurRadius: 14.r,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Question ${_index + 1} of ${_questions.length}',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            SizedBox(height: 8.h),
                            SizedBox(
                              height: 0.26.sh,
                              child: q.image == null
                                  ? Center(
                                      child: Text(q.emoji,
                                          style: TextStyle(fontSize: 70.sp)),
                                    )
                                  : AssetVisual(asset: q.image!, height: 0.26.sh),
                            ),
                            SizedBox(height: 8.h),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    q.prompt,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 19.sp,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: _speakPrompt,
                                  icon: Icon(
                                    Icons.volume_up_rounded,
                                    size: 28.sp,
                                    color: const Color(0xFFFF6B6B),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 14.h),
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        mainAxisSpacing: 10.h,
                        crossAxisSpacing: 10.w,
                        childAspectRatio: 2.4,
                        children: List.generate(q.options.length, (i) {
                          Color bg = Colors.white;
                          Color fg = Colors.black87;
                          if (_locked) {
                            if (i == q.answer) {
                              bg = Colors.green;
                              fg = Colors.white;
                            } else if (i == _selected) {
                              bg = Colors.red.shade400;
                              fg = Colors.white;
                            }
                          }
                          return GestureDetector(
                            onTap: () => _answer(i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              alignment: Alignment.center,
                              padding: EdgeInsets.symmetric(horizontal: 8.w),
                              decoration: BoxDecoration(
                                color: bg,
                                borderRadius: BorderRadius.circular(18.r),
                                border: Border.all(
                                  color: const Color(0xFFFF8E53),
                                  width: 2.w,
                                ),
                              ),
                              child: Text(
                                q.options[i],
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.bold,
                                  color: fg,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
