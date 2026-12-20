import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:kids_learning_app/core/audio_service.dart';
import 'package:kids_learning_app/model/sticker.dart';

/// Shows one "New sticker!" dialog per reveal, one after another.
Future<void> showStickerReveals(
  BuildContext context,
  List<StickerReveal> reveals,
) async {
  for (final r in reveals) {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _StickerRevealDialog(reveal: r),
    );
  }
}

class _StickerRevealDialog extends StatefulWidget {
  final StickerReveal reveal;
  const _StickerRevealDialog({required this.reveal});

  @override
  State<_StickerRevealDialog> createState() => _StickerRevealDialogState();
}

class _StickerRevealDialogState extends State<_StickerRevealDialog> {
  @override
  void initState() {
    super.initState();
    AppAudio.instance
        .speak('New sticker! ${widget.reveal.sticker.name}', rate: 0.5);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.reveal.sticker;
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: EdgeInsets.all(20.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28.r),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '🎉 New Sticker! 🎉',
              style: TextStyle(
                fontSize: 22.sp,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFFF6B6B),
              ),
            ),
            SizedBox(height: 14.h),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 900),
              curve: Curves.elasticOut,
              builder: (context, value, child) =>
                  Transform.scale(scale: value, child: child),
              child: Container(
                width: 140.w,
                height: 140.w,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: s.color.withValues(alpha: 0.6),
                  shape: BoxShape.circle,
                  border: Border.all(color: s.color, width: 5.w),
                ),
                child: Text(s.emoji, style: TextStyle(fontSize: 72.sp)),
              ),
            ),
            SizedBox(height: 12.h),
            Text(
              s.name,
              style: TextStyle(fontSize: 24.sp, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 4.h),
            Text(
              widget.reveal.reason,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.sp, color: Colors.grey.shade700),
            ),
            SizedBox(height: 16.h),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6B6B),
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(horizontal: 28.w, vertical: 10.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20.r),
                ),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Yay! 🎊', style: TextStyle(fontSize: 16.sp)),
            ),
          ],
        ),
      ),
    );
  }
}
