import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:kids_learning_app/core/audio_service.dart';
import 'package:kids_learning_app/core/progress_provider.dart';
import 'package:kids_learning_app/model/sticker.dart';
import 'package:kids_learning_app/widgets/ad_banner.dart';
import 'package:kids_learning_app/widgets/rewarded_flow.dart';
import 'package:kids_learning_app/widgets/sticker_reveal.dart';
import 'package:provider/provider.dart';

class StickerAlbumPage extends StatelessWidget {
  const StickerAlbumPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.of(context).size.width > 600;
    return Scaffold(
      backgroundColor: const Color(0xFFFFF3E0),
      appBar: AppBar(
        backgroundColor: const Color(0xFF9C27B0),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          '🎁 My Stickers',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20.sp,
          ),
        ),
      ),
      bottomNavigationBar: const AdBanner(),
      body: SafeArea(
        child: Consumer<ProgressProvider>(
          builder: (context, progress, _) {
            final total = StickerCatalog.total;
            final have = progress.stickerCount;
            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 4.h),
                  child: Column(
                    children: [
                      Text(
                        '$have / $total collected',
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 6.h),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10.r),
                        child: LinearProgressIndicator(
                          value: total == 0 ? 0 : have / total,
                          minHeight: 12.h,
                          backgroundColor: Colors.grey.shade300,
                          color: const Color(0xFF9C27B0),
                        ),
                      ),
                    ],
                  ),
                ),
                if (have < total && progress.bonusStickersLeft > 0)
                  RewardedReady(
                    builder: (_) => Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.w),
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFA000),
                          foregroundColor: Colors.white,
                          minimumSize: Size(double.infinity, 44.h),
                        ),
                        icon: const Icon(Icons.ondemand_video_rounded),
                        label: Text(
                          'Free sticker: watch a video (${progress.bonusStickersLeft} left today)',
                          style: TextStyle(fontSize: 13.sp),
                        ),
                        onPressed: () async {
                          final ok = await watchAdForReward(context);
                          if (!ok || !context.mounted) return;
                          await progress.grantBonusSticker();
                          if (!context.mounted) return;
                          await showStickerReveals(
                            context,
                            progress.takePendingReveals(),
                          );
                        },
                      ),
                    ),
                  ),
                Expanded(
                  child: GridView.builder(
                    padding: EdgeInsets.all(12.w),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: isTablet ? 6 : 4,
                      mainAxisSpacing: 10.h,
                      crossAxisSpacing: 10.w,
                    ),
                    itemCount: total,
                    itemBuilder: (context, i) {
                      final s = StickerCatalog.all[i];
                      final unlocked = progress.hasSticker(s.id);
                      return GestureDetector(
                        onTap: () {
                          if (unlocked) {
                            AppAudio.instance.speak(s.name);
                          } else {
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    '🔒 Play the Daily Challenge and games to win more stickers!',
                                  ),
                                ),
                              );
                          }
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: unlocked
                                ? s.color.withValues(alpha: 0.6)
                                : Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(18.r),
                            border: Border.all(
                              color: unlocked ? s.color : Colors.grey.shade400,
                              width: 3.w,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: unlocked
                              ? Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(s.emoji,
                                        style: TextStyle(fontSize: 34.sp)),
                                    Text(
                                      s.name,
                                      style: TextStyle(
                                        fontSize: 10.sp,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                )
                              : Text('🔒', style: TextStyle(fontSize: 28.sp)),
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  width: double.infinity,
                  margin: EdgeInsets.all(12.w),
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18.r),
                  ),
                  child: Text(
                    '🎯 Daily Challenge chest   🔥 Streaks: 3, 7, 14, 30 days   '
                    '⭐ Every ${ProgressProvider.starsPerSticker} stars',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.sp, color: Colors.grey.shade800),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
