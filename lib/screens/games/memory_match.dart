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
import 'package:kids_learning_app/widgets/rewarded_flow.dart';
import 'package:provider/provider.dart';

class _Item {
  final String name;
  final String image;
  const _Item(this.name, this.image);
}

class _MemCard {
  final _Item item;
  bool up = false;
  bool matched = false;
  _MemCard(this.item);
}

class _Level {
  final String label;
  final String emoji;
  final int pairs;
  final int cols;
  final int rows;
  const _Level(this.label, this.emoji, this.pairs, this.cols, this.rows);
}

const _levels = [
  _Level('Easy', '🐣', 4, 4, 2),
  _Level('Medium', '🐥', 6, 3, 4),
  _Level('Hard', '🦉', 8, 4, 4),
];

class MemoryMatchPage extends StatefulWidget {
  const MemoryMatchPage({super.key});

  @override
  State<MemoryMatchPage> createState() => _MemoryMatchPageState();
}

class _MemoryMatchPageState extends State<MemoryMatchPage> {
  final Random _rnd = Random();
  _Level? _level;
  List<_MemCard> _cards = [];
  final List<int> _flipped = [];
  bool _busy = false;
  int _moves = 0;
  int _matches = 0;
  bool _peeked = false;

  @override
  void dispose() {
    AppAudio.instance.stop();
    super.dispose();
  }

  List<_Item> _randomTheme() {
    final animals =
        AppConstants.animals.map((a) => _Item(a.name, a.svgAsset)).toList();
    final birds =
        AppConstants.birds.map((b) => _Item(b.name, b.jpgAsset)).toList();
    final fruits =
        AppConstants.Fruits.map((f) => _Item(f.name, f.svgAsset)).toList();
    // The weekly theme decides the pictures when it matches a card set.
    switch (DailyPlan.themeFor(DateTime.now()).id) {
      case 'animals':
        return animals;
      case 'birds':
        return birds;
      case 'fruits':
        return fruits;
    }
    final themes = <List<_Item>>[animals, birds, fruits];
    return themes[_rnd.nextInt(themes.length)];
  }

  void _start(_Level level) {
    final pool = _randomTheme()..shuffle(_rnd);
    final chosen = pool.take(level.pairs).toList();
    final cards = <_MemCard>[
      for (final item in chosen) ...[_MemCard(item), _MemCard(item)],
    ]..shuffle(_rnd);
    setState(() {
      _level = level;
      _cards = cards;
      _flipped.clear();
      _busy = false;
      _moves = 0;
      _matches = 0;
      _peeked = false;
    });
    AppAudio.instance.speak('Find the matching pairs!');
  }

  void _onTap(int i) {
    if (_busy) return;
    final c = _cards[i];
    if (c.up || c.matched) return;
    setState(() {
      c.up = true;
      _flipped.add(i);
    });
    if (_flipped.length == 2) {
      _moves++;
      _busy = true;
      _checkPair();
    }
  }

  Future<void> _checkPair() async {
    final a = _cards[_flipped[0]];
    final b = _cards[_flipped[1]];
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    if (a.item.name == b.item.name) {
      setState(() {
        a.matched = true;
        b.matched = true;
        _matches++;
        _flipped.clear();
        _busy = false;
      });
      AppAudio.instance.speak(a.item.name, rate: 0.5);
      if (_matches == _level!.pairs) {
        await Future.delayed(const Duration(milliseconds: 1200));
        if (mounted) await _win();
      }
    } else {
      setState(() {
        a.up = false;
        b.up = false;
        _flipped.clear();
        _busy = false;
      });
    }
  }

  /// Rewarded hint: show every card for a moment (once per game).
  Future<void> _peek() async {
    if (_busy || _peeked) return;
    final ok = await watchAdForReward(context);
    if (!ok || !mounted) return;
    setState(() {
      _peeked = true;
      _busy = true;
      for (final c in _cards) {
        if (!c.matched) c.up = true;
      }
    });
    await Future.delayed(const Duration(milliseconds: 2500));
    if (!mounted) return;
    setState(() {
      for (final c in _cards) {
        if (!c.matched) c.up = false;
      }
      _flipped.clear();
      _busy = false;
    });
  }

  Future<void> _win() async {
    final level = _level!;
    final ratio = _moves / level.pairs;
    final stars = ratio <= 1.7 ? 3 : ratio <= 2.7 ? 2 : 1;
    final progress = context.read<ProgressProvider>();
    await progress.addStars(stars);
    final bonus = await progress.claimTodayGameBonus('memory');
    if (!mounted) return;
    await AdService.instance.interstitialThenContinue();
    if (!mounted) return;
    await showGameResult(
      context,
      title: 'You found them all!',
      message: '${level.label} level done in $_moves moves',
      stars: stars,
      doubleStars: stars,
      bonusText: bonus > 0
          ? '+$stars ⭐ and +$bonus ⭐ Game of the Day bonus! 🎉'
          : '+$stars ⭐',
      onPlayAgain: () => setState(() => _level = null),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE3F2FD),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2196F3),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          '🃏 Memory Match',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20.sp,
          ),
        ),
        actions: [
          if (_level != null)
            Padding(
              padding: EdgeInsets.only(right: 14.w),
              child: Center(
                child: Text(
                  'Moves: $_moves',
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
      body: SafeArea(child: _level == null ? _levelPicker() : _board()),
    );
  }

  Widget _levelPicker() {
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(20.w),
        child: Column(
          children: [
            Text('Pick a level', style: TextStyle(fontSize: 24.sp, fontWeight: FontWeight.bold)),
            SizedBox(height: 6.h),
            Text(
              'Flip two cards. Find the matching pairs!',
              style: TextStyle(fontSize: 14.sp, color: Colors.grey.shade700),
            ),
            SizedBox(height: 20.h),
            for (final l in _levels)
              Padding(
                padding: EdgeInsets.only(bottom: 14.h),
                child: GestureDetector(
                  onTap: () => _start(l),
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(vertical: 16.h, horizontal: 20.w),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22.r),
                      border: Border.all(color: const Color(0xFF2196F3), width: 3.w),
                    ),
                    child: Row(
                      children: [
                        Text(l.emoji, style: TextStyle(fontSize: 38.sp)),
                        SizedBox(width: 14.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l.label,
                                  style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.bold)),
                              Text('${l.pairs} pairs',
                                  style: TextStyle(fontSize: 13.sp, color: Colors.grey.shade700)),
                            ],
                          ),
                        ),
                        Icon(Icons.play_circle_fill_rounded,
                            size: 34.sp, color: const Color(0xFF2196F3)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _board() {
    final level = _level!;
    return Column(
      children: [
        Expanded(child: _grid(level)),
        if (!_peeked)
          RewardedReady(
            builder: (_) => Padding(
              padding: EdgeInsets.only(bottom: 8.h),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFA000),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.visibility_rounded),
                label: const Text('Peek at the cards (watch a video)'),
                onPressed: _peek,
              ),
            ),
          ),
      ],
    );
  }

  Widget _grid(_Level level) {
    return LayoutBuilder(
      builder: (context, box) {
        const pad = 12.0;
        const gap = 8.0;
        final w = (box.maxWidth - pad * 2 - gap * (level.cols - 1)) / level.cols;
        final h = (box.maxHeight - pad * 2 - gap * (level.rows - 1)) / level.rows;
        return Padding(
          padding: const EdgeInsets.all(pad),
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: level.cols,
              mainAxisSpacing: gap,
              crossAxisSpacing: gap,
              childAspectRatio: w / h,
            ),
            itemCount: _cards.length,
            itemBuilder: (context, i) => _FlipCard(
              card: _cards[i],
              onTap: () => _onTap(i),
            ),
          ),
        );
      },
    );
  }
}

class _FlipCard extends StatelessWidget {
  final _MemCard card;
  final VoidCallback onTap;
  const _FlipCard({required this.card, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final up = card.up || card.matched;
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: up ? pi : 0),
        duration: const Duration(milliseconds: 350),
        builder: (context, angle, _) {
          final showFront = angle > pi / 2;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(angle),
            child: showFront
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.rotationY(pi),
                    child: _front(),
                  )
                : _back(),
          );
        },
      ),
    );
  }

  Widget _back() => Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF42A5F5), Color(0xFF7E57C2)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: Colors.white, width: 3.w),
        ),
        alignment: Alignment.center,
        child: Text('❓', style: TextStyle(fontSize: 30.sp)),
      );

  Widget _front() => Container(
        padding: EdgeInsets.all(6.w),
        decoration: BoxDecoration(
          color: card.matched ? Colors.green.shade50 : Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: card.matched ? Colors.green : const Color(0xFFFF8E53),
            width: 3.w,
          ),
        ),
        child: Column(
          children: [
            Expanded(child: AssetVisual(asset: card.item.image)),
            Text(
              card.item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );
}
