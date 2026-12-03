import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/app_theme.dart';
import 'providers/game_provider.dart';
import 'providers/progress_provider.dart';
import 'screens/home_screen.dart';
import 'services/sound_manager.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(
    [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown],
  );
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  final storage = await StorageService.create();
  final progress = ProgressProvider(storage);
  final sound = SoundManager(progress);
  await sound.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ProgressProvider>.value(value: progress),
        Provider<SoundManager>.value(value: sound),
        ChangeNotifierProvider<GameProvider>(
          create: (_) => GameProvider(progress, sound),
        ),
      ],
      child: const WaterSortApp(),
    ),
  );
}

class WaterSortApp extends StatelessWidget {
  const WaterSortApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Color Water Sort',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      home: const HomeScreen(),
    );
  }
}
