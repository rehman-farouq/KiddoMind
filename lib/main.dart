import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:kids_learning_app/core/ad_service.dart';
import 'package:kids_learning_app/core/audio_service.dart';
import 'package:kids_learning_app/core/progress_provider.dart';
import 'package:kids_learning_app/utils/route/route_constant.dart';
import 'package:kids_learning_app/utils/route/routes.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppAudio.instance.init();
  unawaited(AdService.instance.init());
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(375, 812),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        return ChangeNotifierProvider(
          create: (_) => ProgressProvider(),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'KiddoMind',
            theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.pink),
            initialRoute: AllRoutesConstant.splashRoute,
            onGenerateRoute: Routers.generateRoute,
          ),
        );
      },
    );
  }
}
