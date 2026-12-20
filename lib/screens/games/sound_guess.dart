import 'dart:math';

import 'package:flutter/foundation.dart';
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

class _Creature {
  final String name;
  final String image;
  final String sound;
  const _Creature(this.name, this.image, this.sound);
}

class _Round {
  final _Creature answer;
  final List<_Creature> options;
  const _Round(this.answer, this.options);
}

class SoundGuessPage extends StatefulWidget {
  const SoundGuessPage({super.key});

  @override
  State<SoundGuessPage> createState() => _SoundGuessPageState();
}

class _SoundGuessPageState extends State<SoundGuessPage> {
  static const int _rounds = 8;
  final Random _rnd = Random();

  late List<_Round> _game;
  int _index = 0;
  int _score = 0;
  bool _triedWrong = false;
  bool _solved = false;
  final Set<String> _wrong = {};

  /// Bumped on every sound request so a late/stale request never plays.
  int _soundToken = 0;

  @override
  void initState() {
    super.initState();
    _newGame();
  }

  @override
  void dispose() {
    AppAudio.instance.stop();
    super.dispose();
  }

  void _newGame() {
    final animals = AppConstants.animals
        .map((a) => _Creature(a.name, a.svgAsset, a.soundAsset))
        .toList();
    final birds = AppConstants.birds
        .map((b) => _Creature(b.name, b.jpgAsset, b.soundAsset))
        .toList();

    final rounds = <_Round>[];
    for (var i = 0; i < _rounds; i++) {
      // Animal Week / Bird Week uses only that group, other weeks mix both.
      final themeId = DailyPlan.themeFor(DateTime.now()).id;
      final pool = themeId == 'animals'
          ? animals
          : themeId == 'birds'
              ? birds
              : (i.isEven ? animals : birds);
      final shuffled = List<_Creature>.from(pool)..shuffle(_rnd);
      final answer = shuffled.first;
      final options = <_Creature>[answer, ...shuffled.skip(1).take(2)]
        ..shuffle(_rnd);
      rounds.add(_Round(answer, options));
    }
    rounds.shuffle(_rnd);
    setState(() {
      _game = rounds;
      _index = 0;
      _score = 0;
      _triedWrong = false;
      _solved = false;
      _wrong.clear();
    });
    _playSound(delay: const Duration(milliseconds: 600));
  }

  /// Plays the sound of the CURRENT round's creature. The creature is read
  /// once, up front, and any older pending request is dropped, so the sound
  /// you hear always belongs to the round on the screen.
  Future<void> _playSound({Duration delay = Duration.zero}) async {
    final token = ++_soundToken;
    final creature = _game[_index].answer;
    if (delay > Duration.zero) await Future.delayed(delay);
    if (!mounted || token != _soundToken) return;
    await AppAudio.instance.stop(); // also stops any spoken "Yes! It's a ..."
    if (!mounted || token != _soundToken) return;
    await AppAudio.instance.playAsset(creature.sound);
  }

  Future<void> _pick(_Creature c) async {
    if (_solved || _wrong.contains(c.name)) return;
    final round = _game[_index];
    if (c.name == round.answer.name) {
      setState(() => _solved = true);
      if (!_triedWrong) _score++;
      await AppAudio.instance.stop();
      AppAudio.instance.speak("Yes! It's a ${c.name}!", rate: 0.55, pitch: 1.3);
      await Future.delayed(const Duration(milliseconds: 1900));
      if (!mounted) return;
      if (_index + 1 >= _game.length) {
        await _finish();
      } else {
        setState(() {
          _index++;
          _triedWrong = false;
          _solved = false;
          _wrong.clear();
        });
        _playSound();
      }
    } else {
      setState(() {
        _triedWrong = true;
        _wrong.add(c.name);
      });
      await AppAudio.instance.stop();
      AppAudio.instance.speak('Try again!', rate: 0.55, pitch: 1.3);
      final roundAtTap = _index;
      await Future.delayed(const Duration(milliseconds: 1200));
      if (mounted && !_solved && roundAtTap == _index) _playSound();
    }
  }

  Future<void> _finish() async {
    final stars = _score >= 7 ? 3 : _score >= 5 ? 2 : 1;
    final progress = context.read<ProgressProvider>();
    await progress.addStars(stars);
    final bonus = await progress.claimTodayGameBonus('sound');
    if (!mounted) return;
    await AdService.instance.interstitialThenContinue();
    if (!mounted) return;
    await showGameResult(
      context,
      title: 'Great listening!',
      message: 'You guessed $_score of $_rounds on the first try',
      stars: stars,
      doubleStars: stars,
      bonusText: bonus > 0
          ? '+$stars ⭐ and +$bonus ⭐ Game of the Day bonus! 🎉'
          : '+$stars ⭐',
      onPlayAgain: _newGame,
    );
  }

  @override
  Widget build(BuildContext context) {
    final round = _game[_index];
    return Scaffold(
      backgroundColor: const Color(0xFFF3E5F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFF9C27B0),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          '🔊 Guess the Sound',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20.sp,
          ),
        ),
        actions: [
          Padding(
            padding: EdgeInsets.only(right: 14.w),
            child: Center(
              child: Text(
                '${_index + 1}/$_rounds',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const AdBanner(),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(14.w),
          child: Column(
            children: [
              SizedBox(height: 8.h),
              Text(
                'Who makes this sound?',
                style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 14.h),
              GestureDetector(
                onTap: () => _playSound(),
                child: Container(
                  width: 120.w,
                  height: 120.w,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFAB47BC), Color(0xFF7E57C2)],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.purple.withValues(alpha: 0.35),
                        blurRadius: 18.r,
                        spreadRadius: 3.r,
                      ),
                    ],
                  ),
                  child: Icon(Icons.volume_up_rounded,
                      color: Colors.white, size: 60.sp),
                ),
              ),
              SizedBox(height: 8.h),
              Text('Tap to hear again',
                  style: TextStyle(fontSize: 12.sp, color: Colors.grey.shade700)),
              // Debug builds only: shows which creature/file this round plays.
              if (kDebugMode)
                Text(
                  'DEBUG: ${round.answer.name} → ${round.answer.sound.split('/').last}',
                  style: TextStyle(fontSize: 11.sp, color: Colors.red),
                ),
              SizedBox(height: 18.h),
              Expanded(
                child: Row(
                  children: [
                    for (final c in round.options)
                      Expanded(child: _option(c, round)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _option(_Creature c, _Round round) {
    final isAnswer = c.name == round.answer.name;
    final wrong = _wrong.contains(c.name);
    Color border = const Color(0xFFAB47BC);
    Color bg = Colors.white;
    if (_solved && isAnswer) {
      border = Colors.green;
      bg = Colors.green.shade50;
    } else if (wrong) {
      border = Colors.red.shade400;
      bg = Colors.red.shade50;
    }
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 20.h),
      child: GestureDetector(
        onTap: () => _pick(c),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: EdgeInsets.all(6.w),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(color: border, width: 3.w),
          ),
          child: Column(
            children: [
              Expanded(child: AssetVisual(asset: c.image)),
              SizedBox(height: 4.h),
              Text(
                c.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
