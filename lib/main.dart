import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_phone/app/app_gate.dart';
import 'package:zerotrust_phone/app/native_strings.dart';
import 'package:zerotrust_phone/app/phone_config.dart';
import 'package:zerotrust_phone/call/in_call_app.dart';
import 'package:zerotrust_phone/l10n/l10n.dart';
import 'package:zerotrust_phone/pages/medical_id_lock_screen.dart';

/// The account server, the language from Settings, the links in account
/// emails (before the first screen), then the dialer.
Future<void> main() => ztRunApp(
  config: phoneAppConfig,
  beforeStart: () => dotenv.load(fileName: '.env'),
  server: () => ZtServer.fromEnv(dotenv.env),
  app: const ZeroTrustPhoneApp(),
);

/// The in-call screen's own entry point (see CallActivity.kt). No account,
/// no vault and no network: a call must show at once, even when locked.
@pragma('vm:entry-point')
Future<void> callMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The language picked in settings, but never hold up a ringing call for
  // it: after a moment the screen shows and switches when it's read.
  await ZtLanguageController.preload().timeout(
    const Duration(milliseconds: 150),
    onTimeout: () {},
  );
  runApp(
    ProviderScope(
      overrides: [ztAppConfigProvider.overrideWithValue(phoneAppConfig)],
      child: const InCallApp(),
    ),
  );
}

/// The lock screen Medical ID's own entry point (see MedicalIdActivity.kt).
/// No account, no vault and no network: whoever holds the locked phone
/// sees the card the user chose to keep for the lock screen, nothing else.
@pragma('vm:entry-point')
Future<void> medicalIdMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ZtLanguageController.preload().timeout(
    const Duration(milliseconds: 150),
    onTimeout: () {},
  );
  runApp(
    ProviderScope(
      overrides: [ztAppConfigProvider.overrideWithValue(phoneAppConfig)],
      child: const MedicalIdLockApp(),
    ),
  );
}

class ZeroTrustPhoneApp extends StatelessWidget {
  const ZeroTrustPhoneApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ZtAppFrame(
      // On-device task switcher label; the store name is Zero-Trust Phone.
      title: 'ZT Phone',
      localizationsDelegates: const [AppL10n.delegate],
      home: const AppGate(),
      // Notifications shown by Android follow the app's language too.
      builder: (BuildContext context, Widget? child) =>
          NativeStringsSync(child: child!),
    );
  }
}
