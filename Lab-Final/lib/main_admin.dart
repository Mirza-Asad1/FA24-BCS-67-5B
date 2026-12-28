import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/app_environment.dart';
import 'core/theme/fixmate_theme.dart';
import 'data/ai/ai_service_client.dart';
import 'data/auth/admin_account_service.dart';
import 'data/firebase/firebase_initializer.dart';
import 'data/notifications/push_service.dart';
import 'data/repositories/fixmate_store.dart';
import 'data/repositories/remote_data_sync.dart';
import 'features/admin/presentation/screens/admin_console_screen.dart';

/// Separate responsive web Admin Console entrypoint (Brief §2, §11).
/// Keeps Admin navigation completely isolated from Customer & Provider mobile UI.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final environment = AppEnvironment.fromDartDefines();
  await initializeFixMateFirebase(environment);
  if (environment.backendMode == BackendMode.localDemo) {
    runApp(const ProviderScope(child: FixMateAdminApp()));
    return;
  }

  final container = ProviderContainer(
    overrides: [
      firebaseModeProvider.overrideWithValue(true),
      remoteDataWriterProvider.overrideWith((ref) => FirestoreDataWriter()),
      pushSenderProvider.overrideWith(
        (ref) => HttpPushSender(resolveAiApiBaseUrl()),
      ),
      adminAccountServiceProvider.overrideWith(
        (ref) => AdminAccountService(ref.watch(fixMateStoreProvider.notifier)),
      ),
    ],
  );
  await container.read(adminAccountServiceProvider)!.restoreSession();
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const FixMateAdminApp(),
    ),
  );
}

final _messengerKey = GlobalKey<ScaffoldMessengerState>();

class FixMateAdminApp extends ConsumerWidget {
  const FixMateAdminApp({super.key, this.useGoogleFonts = true});

  final bool useGoogleFonts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(remoteSaveErrorProvider, (_, message) {
      if (message == null) return;
      _messengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(message)),
      );
      ref.read(remoteSaveErrorProvider.notifier).clear();
    });
    return MaterialApp(
      scaffoldMessengerKey: _messengerKey,
      title: 'FixMate Admin Console',
      debugShowCheckedModeBanner: false,
      theme: FixMateTheme.dark(useGoogleFonts: useGoogleFonts),
      home: const AdminConsoleScreen(),
    );
  }
}
