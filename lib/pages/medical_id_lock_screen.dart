import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_phone/l10n/l10n.dart';
import 'package:zerotrust_phone/services/medical_id.dart';
import 'package:zerotrust_phone/widgets/medical_id_card.dart';

/// What the lock screen card can ask Android for (MedicalIdActivity.kt):
/// call an emergency contact, close the card.
class MedicalIdScreenActions {
  const MedicalIdScreenActions();
  static const MethodChannel _channel = MethodChannel('zt_phone/medical_id');

  Future<void> call(String number) async {
    try {
      await _channel.invokeMethod<void>('call', <String, Object?>{
        'number': number,
      });
    } on MissingPluginException {
      // Not on the Android app (tests).
    } on PlatformException {
      // The number stays on the screen.
    }
  }

  Future<void> close() async {
    try {
      await _channel.invokeMethod<void>('close');
    } on MissingPluginException {
      // Not on the Android app (tests).
    } on PlatformException {
      // Stays open; Back closes it.
    }
  }
}

final medicalIdScreenActionsProvider = Provider<MedicalIdScreenActions>(
  (ref) => const MedicalIdScreenActions(),
);

/// The app MedicalIdActivity runs over the lock screen (`medicalIdMain`):
/// only the Medical ID. No account, no vault, nothing else to reach.
class MedicalIdLockApp extends ConsumerWidget {
  const MedicalIdLockApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ZtThemeBuilder(
    builder: (context, theme, darkTheme, mode) => MaterialApp(
      title: 'ZT Phone',
      debugShowCheckedModeBanner: false,
      locale: ref.watch(ztLanguageProvider),
      supportedLocales: ZtLanguages.supported,
      localizationsDelegates: const [
        AppL10n.delegate,
        ...ZtLanguages.delegates,
      ],
      theme: theme,
      darkTheme: darkTheme,
      themeMode: mode,
      home: const MedicalIdLockScreen(),
    ),
  );
}

class MedicalIdLockScreen extends ConsumerStatefulWidget {
  const MedicalIdLockScreen({super.key});

  @override
  ConsumerState<MedicalIdLockScreen> createState() =>
      _MedicalIdLockScreenState();
}

class _MedicalIdLockScreenState extends ConsumerState<MedicalIdLockScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Opened again later: show the card as it is now, not as first read.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(medicalIdProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppL10n l = context.l10n;
    final AsyncValue<MedicalIdState> state = ref.watch(medicalIdProvider);
    final MedicalIdCard? card = state.value?.card;
    final MedicalIdScreenActions actions = ref.watch(
      medicalIdScreenActionsProvider,
    );
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l.medicalId),
        actions: <Widget>[
          IconButton(
            key: const ValueKey<String>('medical-id-close'),
            tooltip: l.medicalIdClose,
            icon: const Icon(Icons.close),
            onPressed: actions.close,
          ),
        ],
      ),
      body: SafeArea(
        child: state.isLoading
            ? const Center(child: CircularProgressIndicator())
            : card == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(l.medicalIdNone, textAlign: TextAlign.center),
                ),
              )
            : ListView(
                padding: const EdgeInsetsDirectional.only(bottom: 32),
                children: <Widget>[
                  MedicalIdCardView(
                    card: card,
                    onCall: (EmergencyContact c) => actions.call(c.phone),
                  ),
                ],
              ),
      ),
    );
  }
}
