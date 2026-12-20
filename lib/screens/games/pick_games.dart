import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:kids_learning_app/core/ad_service.dart';
import 'package:kids_learning_app/core/audio_service.dart';
import 'package:kids_learning_app/core/progress_provider.dart';
import 'package:kids_learning_app/utils/constant/constants.dart';
import 'package:kids_learning_app/widgets/ad_banner.dart';
import 'package:kids_learning_app/widgets/game_result_dialog.dart';
import 'package:kids_learning_app/widgets/learn/module_widgets.dart';
import 'package:provider/provider.dart';

class _Pic {
  final String name;
  final String image;
  const _Pic(this.name, this.image);
}

class _PickRound {
  /// Image shown big on top (the shadow game). Null for "odd one out".
  final String? heroImage;
  final List<_Pic> options;
  final int answer;
  final String speech;
  const _PickRound({
    required this.options,
    required this.answer,
    required this.speech,
    this.heroImage,
  });
}

String _cap(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

List<_Pic> _animals() =>
    AppConstants.animals.map((a) => _Pic(a.name, a.svgAsset)).toList();
List<_Pic> _birds() =>
    AppConstants.birds.map((b) => _Pic(b.name, b.jpgAsset)).toList();
List<_Pic> _food() =>
    AppConstants.Fruits.map((f) => _Pic(_cap(f.name), f.svgAsset)).toList();
List<_Pic> _planets() =>
    AppConstants.planets.map((p) => _Pic(p.name, p.svgAsset)).toList();

const int _rounds = 8;

// ------------------------------------------------------------------ Shadow

List<_PickRound> _buildShadowRounds(Random r) {
  // Only vector (svg) pictures: they are transparent, so a black filter
  // really makes a shadow.
  final pool = [..._food(), ..._planets()];
  final rounds = <_PickRound>[];
  final used = <String>{};
  while (rounds.length < _rounds) {
    final answer = pool[r.nextInt(pool.length)];
    if (!used.add(answer.name) && used.length < pool.length) continue;
    final others = (pool.where((p) => p.name != answer.name).toList()
          ..shuffle(r))
        .take(2);
    final options = <_Pic>[answer, ...others]..shuffle(r);
    rounds.add(_PickRound(
      heroImage: answer.image,
      options: options,
      answer: options.indexWhere((p) => p.name == answer.name),
      speech: "Yes! It's ${answer.name}!",
    ));
  }
  return rounds;
}

// ---------------------------------------------------------------- Odd one

List<_PickRound> _buildOddRounds(Random r) {
  final groups = <String, List<_Pic>>{
    'animal': _animals(),
    'bird': _birds(),
    'food': _food(),
  };
  final keys = groups.keys.toList();
  final rounds = <_PickRound>[];
  for (var i = 0; i < _rounds; i++) {
    final majority = keys[r.nextInt(keys.length)];
    final odd = (keys.where((k) => k != majority).toList()..shuffle(r)).first;
    final three = (List<_Pic>.from(groups[majority]!)..shuffle(r)).take(3);
    final oddPic = groups[odd]![r.nextInt(groups[odd]!.length)];
    final options = <_Pic>[...three, oddPic]..shuffle(r);
    rounds.add(_PickRound(
      options: options,
      answer: options.indexWhere((p) => p.name == oddPic.name),
      speech: 'Yes! ${oddPic.name} is the odd one out!',
    ));
  }
  return rounds;
}

class ShadowMatchPage extends StatelessWidget {
  const ShadowMatchPage({super.key});

  @override
  Widget build(BuildContext context) => const _PickGamePage(
        gameId: 'shadow',
        title: '🌑 Shadow Match',
        instruction: 'Whose shadow is this?',
        color: Color(0xFF455A64),
        silhouette: true,
        buildRounds: _buildShadowRounds,
      );
}

class OddOneOutPage extends StatelessWidget {
  const OddOneOutPage({super.key});

  @override
  Widget build(BuildContext context) => const _PickGamePage(
        gameId: 'odd',
        title: '🔍 Odd One Out',
        instruction: 'Which one is different?',
        color: Color(0xFF00897B),
        silhouette: false,
        buildRounds: _buildOddRounds,
      );
}

// ----------------------------------------------------------------- Shared

class _PickGamePage extends StatefulWidget {
  final String gameId;
  final String title;
  final String instruction;
  final Color color;
  final bool silhouette;
  final List<_PickRound> Function(Random) buildRounds;

  const _PickGamePage({
    required this.gameId,
    required this.title,
    required this.instruction,
    required this.color,
    required this.silhouette,
    required this.buildRounds,
  });

  @override
  State<_PickGamePage> createState() => _PickGamePageState();
}

class _PickGamePageState extends State<_PickGamePage> {
  final Random _rnd = Random();
  late List<_PickRound> _game;
  int _index = 0;
  int _score = 0;
  bool _solved = false;
  bool _triedWrong = false;
  final Set<int> _wrong = {};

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
    setState(() {
      _game = widget.buildRounds(_rnd);
      _index = 0;
      _score = 0;
      _solved = false;
      _triedWrong = false;
      _wrong.clear();
    });
    AppAudio.instance.speak(widget.instruction);
  }

  Future<void> _pick(int i) async {
    if (_solved || _wrong.contains(i)) return;
    final round = _game[_index];
    if (i == round.answer) {
      setState(() => _solved = true);
      if (!_triedWrong) _score++;
      AppAudio.instance.speak(round.speech, rate: 0.55, pitch: 1.3);
      await Future.delayed(const Duration(milliseconds: 1800));
      if (!mounted) return;
      if (_index + 1 >= _game.length) {
        await _finish();
      } else {
        setState(() {
          _index++;
          _solved = false;
          _triedWrong = false;
          _wrong.clear();
        });
        AppAudio.instance.speak(widget.instruction);
      }
    } else {
      setState(() {
        _triedWrong = true;
        _wrong.add(i);
      });
      AppAudio.instance.speak('Try again!', rate: 0.55, pitch: 1.3);
    }
  }

  Future<void> _finish() async {
    final progress = context.read<ProgressProvider>();
    final stars = _score >= 7 ? 3 : _score >= 5 ? 2 : 1;
    await progress.addStars(stars);
    final bonus = await progress.claimTodayGameBonus(widget.gameId);
    if (!mounted) return;
    await AdService.instance.interstitialThenContinue();
    if (!mounted) return;
    await showGameResult(
      context,
      title: 'Well played!',
      message: '$_score of $_rounds right on the first try',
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
    final four = round.options.length == 4;
    return Scaffold(
      backgroundColor: widget.color.withValues(alpha: 0.08),
      appBar: AppBar(
        backgroundColor: widget.color,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          widget.title,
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
                '${_index + 1}/${_game.length}',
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
              Text(
                widget.instruction,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.bold,color: Colors.white),
              ),
              SizedBox(height: 10.h),
              if (round.heroImage != null)
                Container(
                  width: double.infinity,
                  height: 0.22.sh,
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24.r),
                  ),
                  child: widget.silhouette && !_solved
                      ? ColorFiltered(
                          colorFilter: const ColorFilter.mode(
                            Colors.black,
                            BlendMode.srcIn,
                          ),
                          child: AssetVisual(asset: round.heroImage!),
                        )
                      : AssetVisual(asset: round.heroImage!),
                ),
              SizedBox(height: 12.h),
              Expanded(
                child: GridView.count(
                  crossAxisCount: four ? 2 : 3,
                  mainAxisSpacing: 10.h,
                  crossAxisSpacing: 10.w,
                  childAspectRatio: four ? 1.0 : 0.8,
                  children: List.generate(round.options.length, (i) {
                    final p = round.options[i];
                    Color border = widget.color;
                    Color bg = Colors.white;
                    if (_solved && i == round.answer) {
                      border = Colors.green;
                      bg = Colors.green.shade50;
                    } else if (_wrong.contains(i)) {
                      border = Colors.red.shade400;
                      bg = Colors.red.shade50;
                    }
                    return GestureDetector(
                      onTap: () => _pick(i),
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
                            Expanded(child: AssetVisual(asset: p.image)),
                            SizedBox(height: 4.h),
                            Text(
                              p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
