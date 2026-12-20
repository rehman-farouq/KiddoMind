import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:kids_learning_app/core/ad_service.dart';
import 'package:kids_learning_app/core/audio_service.dart';
import 'package:kids_learning_app/core/daily_plan.dart';
import 'package:kids_learning_app/core/progress_provider.dart';
import 'package:kids_learning_app/utils/constant/constants.dart';
import 'package:kids_learning_app/utils/route/route_constant.dart';
import 'package:kids_learning_app/widgets/ad_banner.dart';
import 'package:kids_learning_app/widgets/learn/module_widgets.dart';
import 'package:kids_learning_app/widgets/rewarded_flow.dart';
import 'package:kids_learning_app/widgets/sticker_reveal.dart';
import 'package:provider/provider.dart';

class AnimalFriend {
  final String name;
  final String image;
  final String sound;
  final String kind; // 'Animal' or 'Bird'
  final String fact;
  const AnimalFriend(this.name, this.image, this.sound, this.kind, this.fact);
}

const Map<String, String> _facts = {
  // Animals
  'bear': 'Many bears sleep through the cold winter in a cozy den.',
  'cat': 'A cat can jump many times higher than its own height!',
  'cow': 'A cow has a big tummy with four parts to digest grass.',
  'deer': 'Male deer grow big new antlers every year.',
  'dog': 'A dog can smell things that people cannot smell at all!',
  'elephant': 'An elephant uses its trunk like a hand, a straw and a hose!',
  'fox': 'Foxes have big ears that hear even tiny sounds.',
  'giraffe': 'The giraffe is the tallest animal in the world.',
  'goat': 'Goats are great climbers, even on steep rocks.',
  'horse': 'A horse can sleep while standing up!',
  'kangaroo': 'A baby kangaroo, called a joey, rides in its mum\'s pouch.',
  'lion': 'A lion\'s roar can be heard from very far away.',
  'monkey': 'Many monkeys use their long tails to help them balance.',
  'pig': 'Pigs are very smart animals.',
  'rabbit': 'A rabbit\'s long ears help it hear danger from far away.',
  'sheep': 'Sheep have a woolly coat that is made into warm clothes.',
  'snake': 'A snake has no legs, it slides along the ground.',
  'squirrel': 'Squirrels hide nuts to eat later in the winter.',
  'tiger': 'Every tiger has its own special stripes, like a fingerprint!',
  'zebra': 'No two zebras have the same stripes.',
  // Birds
  'sparrow': 'Sparrows are small birds that like to live near people.',
  'robin': 'The robin has a bright orange-red chest.',
  'crow': 'Crows are clever birds that can solve puzzles.',
  'seagull': 'Seagulls live near the sea and love to eat fish.',
  'duck': 'A duck\'s feathers keep it dry when it swims.',
  'hen': 'A hen lays eggs and keeps them warm until the chicks hatch.',
  'eagle': 'An eagle can spot tiny animals from high up in the sky.',
  'owl': 'An owl can turn its head far around and hunts at night.',
  'hummingbird': 'A hummingbird can hover in the air and even fly backwards!',
  'parrot': 'Parrots can copy the words that people say.',
  'swan': 'A swan glides on the water, and a baby swan is called a cygnet.',
  'goose': 'Geese fly together in the shape of a V.',
  'woodpecker': 'A woodpecker taps trees with its strong beak to find food.',
  'kingfisher': 'A kingfisher dives into the water to catch fish.',
  'ostrich': 'The ostrich is the biggest bird. It cannot fly but runs very fast!',
  'vulture': 'Vultures have sharp eyes and help keep nature clean.',
  'maina': 'The maina can copy sounds, and even some words.',
  'bulbul': 'The bulbul is a bird famous for its sweet singing.',
  'koel': 'The koel is famous for its loud song in the summer.',
  'baya': 'The baya bird weaves a hanging nest out of grass.',
  'bagula': 'The bagula stands very still in the water to catch fish.',
};

class AnimalFriends {
  /// Fixed order: all animals, then all birds (used by the diary).
  static List<AnimalFriend> all() {
    String factFor(String name) =>
        _facts[name.toLowerCase()] ?? 'Say hello to $name!';
    return [
      for (final a in AppConstants.animals)
        AnimalFriend(a.name, a.svgAsset, a.soundAsset, 'Animal', factFor(a.name)),
      for (final b in AppConstants.birds)
        AnimalFriend(b.name, b.jpgAsset, b.soundAsset, 'Bird', factFor(b.name)),
    ];
  }

  /// The same friend all day long; a new one tomorrow. No repeats until every
  /// friend has been shown once.
  static AnimalFriend forDate(DateTime d) {
    final list = all()..shuffle(Random(2026));
    return list[DailyPlan.dayNumber(d) % list.length];
  }
}

// ------------------------------------------------------------ Today page

class TodayAnimalPage extends StatefulWidget {
  const TodayAnimalPage({super.key});

  @override
  State<TodayAnimalPage> createState() => _TodayAnimalPageState();
}

class _TodayAnimalPageState extends State<TodayAnimalPage> {
  late final AnimalFriend _friend = AnimalFriends.forDate(DateTime.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppAudio.instance.speak('Meet the ${_friend.name}!');
    });
  }

  @override
  void dispose() {
    AppAudio.instance.stop();
    super.dispose();
  }

  Future<void> _collect() async {
    final progress = context.read<ProgressProvider>();
    final earned = await progress.collectTodayAnimal(_friend.name);
    if (!mounted) return;
    AppAudio.instance.speak('The ${_friend.name} is in your diary!');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('📔 ${_friend.name} added to your diary! +$earned ⭐')),
      );
    final reveals = progress.takePendingReveals();
    if (reveals.isNotEmpty && mounted) {
      await showStickerReveals(context, reveals);
    }
  }

  Future<void> _bonusFriend() async {
    final progress = context.read<ProgressProvider>();
    final ok = await watchAdForReward(context);
    if (!ok || !mounted) return;
    final free = AnimalFriends.all()
        .where((f) => !progress.hasDiary(f.name) && f.name != _friend.name)
        .toList();
    if (free.isEmpty) return;
    final pick = free[Random().nextInt(free.length)];
    final added = await progress.collectBonusFriend(pick.name);
    if (!mounted || !added) return;
    AppAudio.instance.speak('You met a new friend! The ${pick.name}!');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('🎁 Bonus friend: ${pick.name} is in your diary!')));
    final reveals = progress.takePendingReveals();
    if (reveals.isNotEmpty && mounted) {
      await showStickerReveals(context, reveals);
    }
  }

  @override
  Widget build(BuildContext context) {
    const brown = Color(0xFF8D6E63);
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E1),
      appBar: AppBar(
        backgroundColor: brown,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          '🦁 Animal of the Day',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20.sp,
          ),
        ),
      ),
      bottomNavigationBar: const AdBanner(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(16.w),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(26.r),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.brown.withValues(alpha: 0.2),
                      blurRadius: 14.r,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18.r),
                      child: SizedBox(
                        height: 0.3.sh,
                        width: double.infinity,
                        child: AssetVisual(asset: _friend.image),
                      ),
                    ),
                    SizedBox(height: 10.h),
                    Text(
                      _friend.name,
                      style: TextStyle(
                        fontSize: 30.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      _friend.kind,
                      style: TextStyle(fontSize: 13.sp, color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 14.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFECB3),
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Row(
                  children: [
                    Text('💡', style: TextStyle(fontSize: 28.sp)),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Text(
                        _friend.fact,
                        style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600),
                      ),
                    ),
                    IconButton(
                      onPressed: () => AppAudio.instance
                          .speak('${_friend.name}. ${_friend.fact}', rate: 0.45),
                      icon: Icon(Icons.volume_up_rounded, size: 28.sp, color: brown),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 12.h),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7E57C2),
                  foregroundColor: Colors.white,
                  minimumSize: Size(double.infinity, 48.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                ),
                icon: const Icon(Icons.music_note_rounded),
                label: Text('Hear its sound', style: TextStyle(fontSize: 16.sp)),
                onPressed: () => AppAudio.instance.playAsset(_friend.sound),
              ),
              SizedBox(height: 12.h),
              Consumer<ProgressProvider>(
                builder: (context, p, _) {
                  final done = p.todayAnimalDone;
                  return Column(
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              done ? Colors.green : const Color(0xFFFF6B6B),
                          foregroundColor: Colors.white,
                          minimumSize: Size(double.infinity, 52.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20.r),
                          ),
                        ),
                        icon: Icon(done ? Icons.check_circle : Icons.book_rounded),
                        label: Text(
                          done
                              ? 'In your diary! Come back tomorrow'
                              : 'Put in my diary (+1 ⭐)',
                          style: TextStyle(fontSize: 16.sp),
                        ),
                        onPressed: done ? null : _collect,
                      ),
                      if (p.bonusFriendAvailable &&
                          p.diaryCount < AnimalFriends.all().length)
                        RewardedReady(
                          builder: (_) => Padding(
                            padding: EdgeInsets.only(top: 8.h),
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFFA000),
                                foregroundColor: Colors.white,
                                minimumSize: Size(double.infinity, 46.h),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20.r),
                                ),
                              ),
                              icon: const Icon(Icons.ondemand_video_rounded),
                              label: Text(
                                'Meet a bonus friend (watch a video)',
                                style: TextStyle(fontSize: 14.sp),
                              ),
                              onPressed: _bonusFriend,
                            ),
                          ),
                        ),
                      SizedBox(height: 8.h),
                      TextButton(
                        onPressed: () =>
                            Navigator.pushNamed(context, AllRoutesConstant.diaryRoute),
                        child: Text(
                          '📔 Open my diary (${p.diaryCount}/${AnimalFriends.all().length})',
                          style: TextStyle(fontSize: 15.sp),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ Diary page

class AnimalDiaryPage extends StatelessWidget {
  const AnimalDiaryPage({super.key});

  void _open(BuildContext context, AnimalFriend f, String? date) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
        child: Padding(
          padding: EdgeInsets.all(16.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 0.22.sh,
                width: double.infinity,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16.r),
                  child: AssetVisual(asset: f.image),
                ),
              ),
              SizedBox(height: 8.h),
              Text(f.name,
                  style: TextStyle(fontSize: 24.sp, fontWeight: FontWeight.bold)),
              if (date != null)
                Text('Met on $date',
                    style: TextStyle(fontSize: 12.sp, color: Colors.grey.shade700)),
              SizedBox(height: 8.h),
              Text('💡 ${f.fact}',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 15.sp)),
              SizedBox(height: 10.h),
              Wrap(
                spacing: 8.w,
                children: [
                  ElevatedButton.icon(
                    icon: const Icon(Icons.music_note_rounded),
                    label: const Text('Sound'),
                    onPressed: () => AppAudio.instance.playAsset(f.sound),
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.volume_up_rounded),
                    label: const Text('Listen'),
                    onPressed: () => AppAudio.instance
                        .speak('${f.name}. ${f.fact}', rate: 0.45),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _meetLocked(
    BuildContext context,
    ProgressProvider p,
    AnimalFriend f,
  ) async {
    if (!p.bonusFriendAvailable) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('🔒 Meet new friends in Animal of the Day! Come back tomorrow for a bonus friend.'),
        ));
      return;
    }
    if (!AdService.instance.rewardedReady.value) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('🔒 Meet new friends in Animal of the Day!'),
        ));
      return;
    }
    final wants = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Meet a new friend? 🎁'),
        content: const Text('Watch a short video to meet this friend today. (One bonus friend per day)'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Not now'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Watch video'),
          ),
        ],
      ),
    );
    if (wants != true || !context.mounted) return;
    final ok = await watchAdForReward(context);
    if (!ok || !context.mounted) return;
    final added = await p.collectBonusFriend(f.name);
    if (!added || !context.mounted) return;
    _open(context, f, p.diaryDate(f.name));
    final reveals = p.takePendingReveals();
    if (reveals.isNotEmpty && context.mounted) {
      await showStickerReveals(context, reveals);
    }
  }

  @override
  Widget build(BuildContext context) {
    final friends = AnimalFriends.all();
    const brown = Color(0xFF8D6E63);
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E1),
      appBar: AppBar(
        backgroundColor: brown,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          '📔 My Animal Diary',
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
          builder: (context, p, _) {
            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 4.h),
                  child: Column(
                    children: [
                      Text(
                        '${p.diaryCount} / ${friends.length} friends met',
                        style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 6.h),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10.r),
                        child: LinearProgressIndicator(
                          value: friends.isEmpty ? 0 : p.diaryCount / friends.length,
                          minHeight: 12.h,
                          backgroundColor: Colors.grey.shade300,
                          color: brown,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        'A sticker for every ${ProgressProvider.diaryPerSticker} friends!',
                        style: TextStyle(fontSize: 12.sp, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: EdgeInsets.all(12.w),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 10.h,
                      crossAxisSpacing: 10.w,
                      childAspectRatio: 0.85,
                    ),
                    itemCount: friends.length,
                    itemBuilder: (context, i) {
                      final f = friends[i];
                      final met = p.hasDiary(f.name);
                      return GestureDetector(
                        onTap: met
                            ? () => _open(context, f, p.diaryDate(f.name))
                            : () => _meetLocked(context, p, f),
                        child: Container(
                          padding: EdgeInsets.all(6.w),
                          decoration: BoxDecoration(
                            color: met ? Colors.white : Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(18.r),
                            border: Border.all(
                              color: met ? brown : Colors.grey.shade400,
                              width: 3.w,
                            ),
                          ),
                          child: met
                              ? Column(
                                  children: [
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(12.r),
                                        child: AssetVisual(asset: f.image),
                                      ),
                                    ),
                                    Text(
                                      f.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                )
                              : Center(
                                  child: Text('❔', style: TextStyle(fontSize: 34.sp)),
                                ),
                        ),
                      );
                    },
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
