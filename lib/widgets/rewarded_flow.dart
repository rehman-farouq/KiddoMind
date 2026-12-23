import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:kids_learning_app/core/ad_service.dart';

/// Simple "grown-ups only" check: a multiplication question.
Future<bool> showParentGate(BuildContext context) async {
  final rnd = Random();
  final a = 3 + rnd.nextInt(7);
  final b = 4 + rnd.nextInt(6);
  final answer = a * b;
  final options = <int>{answer};
  while (options.length < 4) {
    final o = answer + rnd.nextInt(21) - 10;
    if (o > 0) options.add(o);
  }
  final shuffled = options.toList()..shuffle(rnd);

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
      title: Text('🔒 Grown-ups only', style: TextStyle(fontSize: 20.sp)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'This will play a video advertisement to get your reward. '
            'To start, ask a parent to solve:',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14.sp),
          ),
          SizedBox(height: 10.h),
          Text(
            '$a × $b = ?',
            style: TextStyle(fontSize: 30.sp, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 14.h),
          Wrap(
            spacing: 10.w,
            runSpacing: 10.h,
            alignment: WrapAlignment.center,
            children: [
              for (final o in shuffled)
                ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(o == answer),
                  child: Text('$o', style: TextStyle(fontSize: 18.sp)),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('No thanks, skip'),
        ),
      ],
    ),
  );
  return ok ?? false;
}

void _snack(BuildContext context, String text) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Parent gate + rewarded video. Returns true if the reward was earned.
/// Rewarded ads are always opt-in: they only start after a parent confirms.
Future<bool> watchAdForReward(BuildContext context) async {
  if (!AdService.instance.rewardedReady.value) {
    _snack(context, 'The video is not ready yet. Please try again in a moment.');
    return false;
  }
  final allowed = await showParentGate(context);
  if (!allowed || !context.mounted) return false;
  final earned = await AdService.instance.showRewarded();
  if (!earned && context.mounted) {
    _snack(context, 'Watch the whole video to get the reward.');
  }
  return earned;
}

/// Rebuilds [builder] only while a rewarded video is ready.
class RewardedReady extends StatelessWidget {
  final WidgetBuilder builder;
  const RewardedReady({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AdService.instance.rewardedReady,
      builder: (context, ready, _) =>
          ready ? builder(context) : const SizedBox.shrink(),
    );
  }
}
