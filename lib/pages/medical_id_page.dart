import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zerotrust_phone/l10n/l10n.dart';
import 'package:zerotrust_phone/services/medical_id.dart';
import 'package:zerotrust_phone/telecom/telecom.dart';
import 'package:zerotrust_phone/widgets/medical_id_card.dart';

/// Whether ZT Meds is installed, so a Medical ID can be asked for.
final medicalIdSourceProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(telecomProvider).medicalIdSource(),
);

/// Whether Android shows the lock screen notice (false: notifications
/// are blocked). Checked again after every change.
final medicalIdNoticeShownProvider = FutureProvider.autoDispose<bool>((
  ref,
) async {
  final MedicalIdState state = await ref.watch(medicalIdProvider.future);
  if (state.card == null || !state.lockScreen) return true;
  return ref.watch(telecomProvider).medicalIdNoticeShown();
});

/// Settings > Medical ID (P-3): get the Medical ID from ZT Meds, see what
/// the lock screen will show, and turn the lock screen notice on or off.
class MedicalIdPage extends ConsumerStatefulWidget {
  const MedicalIdPage({super.key});

  @override
  ConsumerState<MedicalIdPage> createState() => _MedicalIdPageState();
}

class _MedicalIdPageState extends ConsumerState<MedicalIdPage> {
  bool _asking = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back from the system's notification settings: check again.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(medicalIdNoticeShownProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    if (_asking) return;
    setState(() => _asking = true);
    try {
      await ref.read(medicalIdProvider.notifier).fetch();
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppL10n l = context.l10n;
    final ThemeData theme = Theme.of(context);
    final MedicalIdState? state = ref.watch(medicalIdProvider).value;
    final MedicalIdCard? card = state?.card;
    final bool hasMeds = ref.watch(medicalIdSourceProvider).value ?? true;
    final bool shown = ref.watch(medicalIdNoticeShownProvider).value ?? true;
    return Scaffold(
      appBar: AppBar(title: Text(l.medicalId)),
      body: state == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsetsDirectional.only(bottom: 32),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(l.medicalIdBody),
                ),
                if (!hasMeds)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
                    child: Text(
                      l.medicalIdNoMeds,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: FilledButton.icon(
                    key: const ValueKey<String>('medical-id-get'),
                    icon: const Icon(Icons.medical_information_outlined),
                    label: Text(
                      card == null ? l.medicalIdGet : l.medicalIdUpdate,
                    ),
                    onPressed: hasMeds && !_asking ? _fetch : null,
                  ),
                ),
                if (card != null) ...<Widget>[
                  if (card.at != null)
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        16,
                        8,
                        16,
                        0,
                      ),
                      child: Text(
                        l.medicalIdUpdated(
                          medicalIdDate(context, card.at!.toLocal()),
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    key: const ValueKey<String>('medical-id-lock-screen'),
                    secondary: const Icon(Icons.screen_lock_portrait_outlined),
                    title: Text(l.medicalIdLockScreen),
                    subtitle: Text(l.medicalIdLockScreenBody),
                    value: state.lockScreen,
                    onChanged: (bool v) async {
                      await ref
                          .read(medicalIdProvider.notifier)
                          .setLockScreen(v);
                      ref.invalidate(medicalIdNoticeShownProvider);
                    },
                  ),
                  if (!shown)
                    ListTile(
                      leading: Icon(
                        Icons.notifications_off_outlined,
                        color: theme.colorScheme.error,
                      ),
                      title: Text(l.medicalIdNoticeBlocked),
                      trailing: TextButton(
                        onPressed: () async {
                          await ref
                              .read(telecomProvider)
                              .openMedicalIdNoticeSettings();
                        },
                        child: Text(l.medicalIdOpenSettings),
                      ),
                    ),
                  const Divider(),
                  MedicalIdCardView(card: card),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: OutlinedButton.icon(
                      key: const ValueKey<String>('medical-id-remove'),
                      icon: const Icon(Icons.delete_outline),
                      label: Text(l.medicalIdRemove),
                      onPressed: () =>
                          ref.read(medicalIdProvider.notifier).remove(),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
