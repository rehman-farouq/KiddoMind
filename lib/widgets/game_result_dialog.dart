import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:kids_learning_app/core/audio_service.dart';
import 'package:kids_learning_app/core/progress_provider.dart';
import 'package:kids_learning_app/utils/route/route_constant.dart';
import 'package:kids_learning_app/widgets/rewarded_flow.dart';
import 'package:kids_learning_app/widgets/sticker_reveal.dart';
import 'package:provider/provider.dart';

/// End-of-game dialog shared by Daily Challenge, Memory Match, Sound Guess
/// and the Urdu quiz. Shows stars and any stickers unlocked during the game.
Future<void> showGameResult(
  BuildContext context, {
  required String title,
  required String message,
  required int stars,
  String? bonusText,
  VoidCallback? onPlayAgain,
  int doubleStars = 0,
}) async {
  final progress = context.read<ProgressProvider>();
  final reveals = progress.takePendingReveals();
  var claimed = false;
  AppAudio.instance.speak('Well done!', rate: 0.55, pitch: 1.3);

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return StatefulBuilder(builder: (dialogContext, setLocal) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: EdgeInsets.all(20.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28.r),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('🏆', style: TextStyle(fontSize: 54.sp)),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFF6B6B),
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15.sp),
                ),
                SizedBox(height: 10.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    3,
                    (i) => Icon(
                      i < stars ? Icons.star_rounded : Icons.star_border_rounded,
                      color: Colors.amber,
                      size: 40.sp,
                    ),
                  ),
                ),
                if (bonusText != null) ...[
                  SizedBox(height: 6.h),
                  Text(
                    bonusText,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
                if (reveals.isNotEmpty) ...[
                  SizedBox(height: 14.h),
                  Text(
                    '🎁 You won a sticker!',
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10.w,
                    children: [
                      for (final r in reveals)
                        Column(
                          children: [
                            Container(
                              padding: EdgeInsets.all(10.w),
                              decoration: BoxDecoration(
                                color: r.sticker.color.withValues(alpha: 0.6),
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                r.sticker.emoji,
                                style: TextStyle(fontSize: 38.sp),
                              ),
                            ),
                            Text(
                              r.sticker.name,
                              style: TextStyle(fontSize: 12.sp),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
                if (doubleStars > 0) ...[
                  SizedBox(height: 14.h),
                  if (claimed)
                    Text(
                      '✅ Bonus +$doubleStars ⭐ added!',
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade700,
                      ),
                    )
                  else
                    RewardedReady(
                      builder: (_) => ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFA000),
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(
                            horizontal: 16.w,
                            vertical: 10.h,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18.r),
                          ),
                        ),
                        icon: const Icon(Icons.ondemand_video_rounded),
                        label: Text(
                          'Watch a video: +$doubleStars ⭐ bonus',
                          style: TextStyle(fontSize: 13.sp),
                        ),
                        onPressed: () async {
                          final ok = await watchAdForReward(dialogContext);
                          if (!ok || !dialogContext.mounted) return;
                          await progress.addStars(doubleStars);
                          if (!dialogContext.mounted) return;
                          setLocal(() => claimed = true);
                          final more = progress.takePendingReveals();
                          if (more.isNotEmpty) {
                            await showStickerReveals(dialogContext, more);
                          }
                        },
                      ),
                    ),
                ],
                SizedBox(height: 18.h),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: [
                    if (onPlayAgain != null)
                      _btn('Play again 🔁', const Color(0xFF4CAF50), () {
                        Navigator.of(dialogContext).pop();
                        onPlayAgain();
                      }),
                    if (reveals.isNotEmpty)
                      _btn('Stickers 🎁', const Color(0xFF9C27B0), () {
                        Navigator.of(dialogContext).pop();
                        if (context.mounted) {
                          Navigator.of(context)
                              .pushReplacementNamed(AllRoutesConstant.stickersRoute);
                        }
                      }),
                    _btn('Home 🏠', const Color(0xFFFF6B6B), () {
                      Navigator.of(dialogContext).pop();
                      if (context.mounted) Navigator.of(context).pop();
                    }),
                  ],
                ),
              ],
            ),
          ),
        ),
      ));
    },
  );
}

Widget _btn(String label, Color color, VoidCallback onTap) {
  return ElevatedButton(
    style: ElevatedButton.styleFrom(
      backgroundColor: color,
      foregroundColor: Colors.white,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
    ),
    onPressed: onTap,
    child: Text(label, style: TextStyle(fontSize: 14.sp)),
  );
}
