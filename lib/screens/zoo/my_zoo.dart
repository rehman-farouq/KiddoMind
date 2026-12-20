import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:kids_learning_app/core/audio_service.dart';
import 'package:kids_learning_app/core/progress_provider.dart';
import 'package:kids_learning_app/model/sticker.dart';
import 'package:kids_learning_app/widgets/ad_banner.dart';
import 'package:kids_learning_app/widgets/rewarded_flow.dart';
import 'package:kids_learning_app/widgets/sticker_reveal.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Placed {
  final String id;
  double x; // centre, 0..1 of the canvas width
  double y; // centre, 0..1 of the canvas height
  double scale;
  _Placed(this.id, this.x, this.y, this.scale);

  Map<String, dynamic> toJson() => {'id': id, 'x': x, 'y': y, 's': scale};
}

class _Deco {
  final String emoji;
  final double x;
  final double y;
  final double size;
  const _Deco(this.emoji, this.x, this.y, this.size);
}

class _Bg {
  final String name;
  final List<Color> sky;
  final Color ground;
  final double groundTop;
  final List<_Deco> deco;
  const _Bg(this.name, this.sky, this.ground, this.groundTop, this.deco);
}

const List<_Bg> _bgs = [
  _Bg('Garden', [Color(0xFF81D4FA), Color(0xFFE1F5FE)], Color(0xFF81C784), 0.62, [
    _Deco('☀️', 0.86, 0.10, 40),
    _Deco('☁️', 0.20, 0.12, 44),
    _Deco('☁️', 0.60, 0.24, 34),
    _Deco('🌳', 0.08, 0.56, 64),
    _Deco('🌷', 0.92, 0.88, 28),
    _Deco('🌼', 0.14, 0.92, 26),
  ]),
  _Bg('Night', [Color(0xFF1A237E), Color(0xFF3949AB)], Color(0xFF2E7D32), 0.62, [
    _Deco('🌙', 0.86, 0.12, 44),
    _Deco('⭐', 0.20, 0.10, 22),
    _Deco('⭐', 0.50, 0.22, 18),
    _Deco('⭐', 0.70, 0.07, 20),
    _Deco('🌲', 0.09, 0.56, 62),
  ]),
  _Bg('Beach', [Color(0xFF4FC3F7), Color(0xFFB3E5FC)], Color(0xFFFFE082), 0.65, [
    _Deco('☀️', 0.84, 0.10, 40),
    _Deco('🌴', 0.10, 0.55, 66),
    _Deco('🐚', 0.86, 0.90, 28),
    _Deco('🦀', 0.30, 0.93, 26),
  ]),
];

class MyZooPage extends StatefulWidget {
  const MyZooPage({super.key});

  @override
  State<MyZooPage> createState() => _MyZooPageState();
}

class _MyZooPageState extends State<MyZooPage> {
  static const String _kScene = 'zoo_scene_v1';
  static const int _maxItems = 30;

  final Random _rnd = Random();
  final List<_Placed> _items = [];
  int _bg = 0;
  _Placed? _sel;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kScene);
      if (raw != null) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        _bg = ((map['bg'] as num?)?.toInt() ?? 0).clamp(0, _bgs.length - 1);
        final list = (map['items'] as List?) ?? const [];
        for (final e in list) {
          final m = e as Map<String, dynamic>;
          final id = m['id'] as String;
          if (!StickerCatalog.all.any((s) => s.id == id)) continue;
          _items.add(_Placed(
            id,
            (m['x'] as num).toDouble().clamp(0.04, 0.96),
            (m['y'] as num).toDouble().clamp(0.06, 0.94),
            (m['s'] as num).toDouble().clamp(0.6, 2.6),
          ));
        }
      }
    } catch (e) {
      debugPrint('Zoo load failed: $e');
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kScene,
        jsonEncode({'bg': _bg, 'items': _items.map((e) => e.toJson()).toList()}),
      );
    } catch (e) {
      debugPrint('Zoo save failed: $e');
    }
  }

  void _add(Sticker s) {
    if (_items.length >= _maxItems) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('Your zoo is full! Tap a sticker and press 🗑 to make room.'),
        ));
      return;
    }
    final it = _Placed(
      s.id,
      0.3 + _rnd.nextDouble() * 0.4,
      0.35 + _rnd.nextDouble() * 0.35,
      1.0,
    );
    setState(() {
      _items.add(it);
      _sel = it;
    });
    AppAudio.instance.speak(s.name);
    _save();
  }

  Future<void> _clearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear my zoo?'),
        content: const Text('All stickers will be taken off the scene. You keep them in your album.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Yes, clear'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      setState(() {
        _items.clear();
        _sel = null;
      });
      _save();
    }
  }

  Future<void> _freeSticker(ProgressProvider progress) async {
    final ok = await watchAdForReward(context);
    if (!ok || !mounted) return;
    await progress.grantBonusSticker();
    if (!mounted) return;
    await showStickerReveals(context, progress.takePendingReveals());
  }

  void _resizeSelected(double delta) {
    final s = _sel;
    if (s == null) return;
    setState(() => s.scale = (s.scale + delta).clamp(0.6, 2.6));
    _save();
  }

  void _bringToFront() {
    final s = _sel;
    if (s == null) return;
    setState(() {
      _items.remove(s);
      _items.add(s);
    });
    _save();
  }

  void _deleteSelected() {
    final s = _sel;
    if (s == null) return;
    setState(() {
      _items.remove(s);
      _sel = null;
    });
    _save();
  }

  Sticker? _sticker(String id) {
    for (final s in StickerCatalog.all) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<ProgressProvider>();
    final owned = StickerCatalog.all.where((s) => progress.hasSticker(s.id)).toList();
    const green = Color(0xFF43A047);

    return Scaffold(
      backgroundColor: const Color(0xFFE8F5E9),
      appBar: AppBar(
        backgroundColor: green,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          '🏡 My Zoo',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20.sp,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Change background',
            icon: const Icon(Icons.wallpaper_rounded),
            onPressed: () {
              setState(() => _bg = (_bg + 1) % _bgs.length);
              _save();
            },
          ),
          IconButton(
            tooltip: 'Clear',
            icon: const Icon(Icons.delete_sweep_rounded),
            onPressed: _items.isEmpty ? null : _clearAll,
          ),
        ],
      ),
      bottomNavigationBar: const AdBanner(),
      body: SafeArea(
        child: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.all(10.w),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24.r),
                        child: LayoutBuilder(builder: (context, box) {
                          return _canvas(box.maxWidth, box.maxHeight);
                        }),
                      ),
                    ),
                  ),
                  if (progress.bonusStickersLeft > 0 &&
                      progress.stickerCount < StickerCatalog.total)
                    RewardedReady(
                      builder: (_) => Container(
                        width: double.infinity,
                        color: Colors.white,
                        padding: EdgeInsets.only(top: 6.h),
                        child: TextButton.icon(
                          icon: const Icon(Icons.ondemand_video_rounded),
                          label: Text(
                            '🎁 Free sticker: watch a video (${progress.bonusStickersLeft} left today)',
                            style: TextStyle(fontSize: 13.sp),
                          ),
                          onPressed: () => _freeSticker(progress),
                        ),
                      ),
                    ),
                  _tray(owned),
                  SizedBox(height: 6.h),
                ],
              ),
      ),
    );
  }

  Widget _canvas(double w, double h) {
    final bg = _bgs[_bg];
    return Stack(
      children: [
        // sky
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: bg.sky,
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ),
        // ground
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: h * (1 - bg.groundTop),
          child: ColoredBox(color: bg.ground),
        ),
        // decoration
        for (final d in bg.deco)
          Positioned(
            left: d.x * w - d.size / 2,
            top: d.y * h - d.size / 2,
            child: IgnorePointer(
              child: Text(d.emoji, style: TextStyle(fontSize: d.size)),
            ),
          ),
        // tap on empty space = deselect
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => setState(() => _sel = null),
          ),
        ),
        if (_items.isEmpty)
          Center(
            child: Padding(
              padding: EdgeInsets.all(24.w),
              child: Text(
                'Tap a sticker below to put it in your zoo!\nThen drag it anywhere 👆',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black54,
                ),
              ),
            ),
          ),
        // stickers
        for (final it in List<_Placed>.from(_items)) _item(it, w, h),
        // controls for the selected sticker
        if (_sel != null)
          Positioned(
            top: 8,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 6.w),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(24.r),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Smaller',
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () => _resizeSelected(-0.2),
                    ),
                    IconButton(
                      tooltip: 'Bigger',
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () => _resizeSelected(0.2),
                    ),
                    IconButton(
                      tooltip: 'Bring to front',
                      icon: const Icon(Icons.flip_to_front_rounded),
                      onPressed: _bringToFront,
                    ),
                    IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(Icons.delete_rounded, color: Colors.red),
                      onPressed: _deleteSelected,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _item(_Placed it, double w, double h) {
    final s = _sticker(it.id);
    if (s == null) return const SizedBox.shrink();
    final size = 58.w * it.scale;
    final selected = identical(_sel, it);
    return Positioned(
      left: it.x * w - size / 2,
      top: it.y * h - size / 2,
      width: size,
      height: size,
      child: GestureDetector(
        onTap: () => setState(() => _sel = it),
        onPanStart: (_) => setState(() => _sel = it),
        onPanUpdate: (d) {
          setState(() {
            it.x = (it.x + d.delta.dx / w).clamp(0.04, 0.96);
            it.y = (it.y + d.delta.dy / h).clamp(0.06, 0.94);
          });
        },
        onPanEnd: (_) => _save(),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16.r),
            border: selected
                ? Border.all(color: Colors.white, width: 3)
                : null,
            color: selected ? Colors.white.withValues(alpha: 0.25) : null,
          ),
          child: FittedBox(
            fit: BoxFit.contain,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Text(s.emoji, style: const TextStyle(fontSize: 60)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tray(List<Sticker> owned) {
    return Container(
      height: 96.h,
      width: double.infinity,
      decoration: const BoxDecoration(color: Colors.white),
      child: owned.isEmpty
          ? Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: Text(
                  'You have no stickers yet. Win them in the Daily Challenge! 🎁',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14.sp),
                ),
              ),
            )
          : ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              itemCount: owned.length,
              separatorBuilder: (_, __) => SizedBox(width: 10.w),
              itemBuilder: (context, i) {
                final s = owned[i];
                return GestureDetector(
                  onTap: () => _add(s),
                  child: Container(
                    width: 64.w,
                    decoration: BoxDecoration(
                      color: s.color.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(color: s.color, width: 2),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(s.emoji, style: TextStyle(fontSize: 32.sp)),
                        Text(
                          s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10.sp, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
