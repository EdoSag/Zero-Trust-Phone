import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zerotrust_phone/contacts/phone_contact.dart';
import 'package:zerotrust_phone/data/phone_items.dart';
import 'package:zerotrust_phone/services/private_calls.dart';
import 'package:zerotrust_phone/services/vibration_patterns.dart';
import 'package:zerotrust_phone/telecom/telecom.dart';
import 'package:zerotrust_phone/l10n/l10n.dart';

final phoneAccountsProvider = FutureProvider<List<PhoneAccount>>(
  (ref) => ref.watch(telecomProvider).phoneAccounts(),
);

/// A contact's default number and email address (when they have several),
/// own ringtone, "always send to voicemail" (P7) and the SIM to call them
/// with (P6). Encrypted in the account like all Phone data.
class ContactCallSettingsPage extends ConsumerWidget {
  const ContactCallSettingsPage({super.key, required this.contact});

  final PhoneContact contact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ContactCallSettings settings =
        (ref.watch(contactSettingsProvider).value ??
                const <ContactCallSettings>[])
            .where((ContactCallSettings s) => s.contactId == contact.id)
            .firstOrNull ??
        ContactCallSettings(contactId: contact.id);
    final List<PhoneAccount> accounts =
        ref.watch(phoneAccountsProvider).value ?? const <PhoneAccount>[];
    final PhoneData data = ref.read(phoneDataProvider);

    return Scaffold(
      appBar: AppBar(title: Text(contact.name)),
      body: ListView(
        children: <Widget>[
          // The number a tap calls and the address "Send an email" uses.
          if (contact.phones.length > 1)
            ListTile(
              key: const ValueKey<String>('default-number'),
              leading: const Icon(Icons.call_outlined),
              title: Text(context.l10n.defaultNumber),
              subtitle: Text(ltr(contact.callNumber(settings.defaultPhone)!)),
              onTap: () async {
                final String? picked = await _pickDefault(
                  context,
                  title: context.l10n.defaultNumber,
                  values: contact.phones,
                  current: contact.callNumber(settings.defaultPhone)!,
                );
                if (picked == null) return;
                await data.saveContactSettings(
                  settings.copyWith(defaultPhone: () => picked),
                );
              },
            ),
          if (contact.emails.length > 1)
            ListTile(
              key: const ValueKey<String>('default-email'),
              leading: const Icon(Icons.email_outlined),
              title: Text(context.l10n.defaultEmail),
              subtitle: Text(ltr(contact.emailAddress(settings.defaultEmail)!)),
              onTap: () async {
                final String? picked = await _pickDefault(
                  context,
                  title: context.l10n.defaultEmail,
                  values: contact.emails,
                  current: contact.emailAddress(settings.defaultEmail)!,
                );
                if (picked == null) return;
                await data.saveContactSettings(
                  settings.copyWith(defaultEmail: () => picked),
                );
              },
            ),
          ListTile(
            leading: const Icon(Icons.music_note_outlined),
            title: Text(context.l10n.ringtone),
            subtitle: Text(
              settings.ringtone == null
                  ? context.l10n.phoneRingtone
                  : (settings.ringtoneTitle ?? context.l10n.custom),
            ),
            onTap: () async {
              final Telecom telecom = ref.read(telecomProvider);
              final String? picked = await telecom.pickRingtone(
                current: settings.ringtone,
              );
              if (picked == null) return; // Cancelled.
              final String? title = picked.isEmpty
                  ? null
                  : await telecom.ringtoneTitle(picked);
              await data.saveContactSettings(
                settings.copyWith(
                  ringtone: () => picked.isEmpty ? null : picked,
                  ringtoneTitle: () => title,
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.vibration),
            title: Text(context.l10n.vibration),
            subtitle: Text(
              vibrationLabel(
                context.l10n,
                VibrationPattern.of(settings.vibration),
              ),
            ),
            onTap: () => _pickVibration(context, ref, data, settings),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.voicemail),
            title: Text(context.l10n.sendToVoicemail),
            subtitle: Text(context.l10n.sendToVoicemailBody),
            value: settings.toVoicemail,
            onChanged: (bool on) =>
                data.saveContactSettings(settings.copyWith(toVoicemail: on)),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.visibility_off_outlined),
            title: Text(context.l10n.hideMyNumberForContact),
            subtitle: Text(context.l10n.hideMyNumberForContactBody),
            value: settings.hideCallerId,
            onChanged: (bool on) =>
                data.saveContactSettings(settings.copyWith(hideCallerId: on)),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.lock_outline),
            title: Text(context.l10n.privateCallLog),
            subtitle: Text(context.l10n.privateCallLogBody),
            value: settings.privateLog,
            onChanged: (bool on) async {
              // Turning it on: what Android and the carrier still see.
              if (on && await _confirmPrivateLog(context) != true) return;
              await data.saveContactSettings(settings.copyWith(privateLog: on));
              if (!on) return;
              final int moved = await ref
                  .read(privateCallsServiceProvider)
                  .moveExisting(contact);
              if (moved > 0 && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.l10n.movedToVault(moved))),
                );
              }
            },
          ),
          if (accounts.length > 1)
            ListTile(
              leading: const Icon(Icons.sim_card_outlined),
              title: Text(context.l10n.callWith),
              subtitle: Text(
                settings.accountLabel ?? context.l10n.askOrDefault,
              ),
              onTap: () => _pickSim(context, data, settings, accounts),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(context.l10n.callSettingsExplain),
          ),
        ],
      ),
    );
  }

  /// One of [values]; null when the dialog was closed.
  Future<String?> _pickDefault(
    BuildContext context, {
    required String title,
    required List<String> values,
    required String current,
  }) => showDialog<String>(
    context: context,
    builder: (BuildContext d) => SimpleDialog(
      title: Text(title),
      children: <Widget>[
        for (final String v in values)
          SimpleDialogOption(
            onPressed: () => Navigator.of(d).pop(v),
            child: Row(
              children: <Widget>[
                Icon(
                  v == current ? Icons.check : null,
                  color: Theme.of(d).colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(ltr(v))),
              ],
            ),
          ),
      ],
    ),
  );

  Future<void> _pickVibration(
    BuildContext context,
    WidgetRef ref,
    PhoneData data,
    ContactCallSettings settings,
  ) async {
    final Telecom telecom = ref.read(telecomProvider);
    // "" stands for the phone's own vibration; null means cancelled.
    final String? picked = await showDialog<String>(
      context: context,
      builder: (BuildContext d) => _VibrationDialog(
        current: VibrationPattern.of(settings.vibration),
        preview: telecom.previewVibration,
      ),
    );
    if (picked == null) return;
    await data.saveContactSettings(
      settings.copyWith(vibration: () => picked.isEmpty ? null : picked),
    );
  }

  Future<void> _pickSim(
    BuildContext context,
    PhoneData data,
    ContactCallSettings settings,
    List<PhoneAccount> accounts,
  ) async {
    final PhoneAccount? picked = await showDialog<PhoneAccount?>(
      context: context,
      builder: (BuildContext d) => SimpleDialog(
        title: Text(d.l10n.callWith),
        children: <Widget>[
          SimpleDialogOption(
            onPressed: () =>
                Navigator.of(d).pop(const PhoneAccount(id: '', label: '')),
            child: Text(d.l10n.askOrDefault),
          ),
          for (final PhoneAccount a in accounts)
            SimpleDialogOption(
              onPressed: () => Navigator.of(d).pop(a),
              child: Text(a.label),
            ),
        ],
      ),
    );
    if (picked == null) return;
    await data.saveContactSettings(
      settings.copyWith(
        accountId: () => picked.id.isEmpty ? null : picked.id,
        accountLabel: () => picked.id.isEmpty ? null : picked.label,
      ),
    );
  }
}

/// The limits of the private call log (P23), before it's switched on.
Future<bool?> _confirmPrivateLog(BuildContext context) {
  final AppL10n l = context.l10n;
  Widget point(String text) => Padding(
    padding: const EdgeInsetsDirectional.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text('•  '),
        Expanded(child: Text(text)),
      ],
    ),
  );
  return showDialog<bool>(
    context: context,
    builder: (BuildContext dialog) => AlertDialog(
      icon: const Icon(Icons.lock_outline),
      title: Text(l.privateLogLimitsTitle),
      content: SingleChildScrollView(
        child: Column(
          key: const ValueKey<String>('private-log-limits'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l.privateLogLimitsIntro),
            point(l.privateLogLimitSeconds),
            point(l.privateLogLimitDefault),
            point(l.privateLogLimitCarrier),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(false),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialog).pop(true),
          child: Text(l.turnOn),
        ),
      ],
    ),
  );
}

/// A pattern's name; null is the phone's own vibration.
String vibrationLabel(AppL10n l, VibrationPattern? pattern) =>
    switch (pattern) {
      null => l.phoneVibration,
      VibrationPattern.short => l.vibrationShort,
      VibrationPattern.long => l.vibrationLong,
      VibrationPattern.heartbeat => l.vibrationHeartbeat,
      VibrationPattern.rapid => l.vibrationRapid,
      VibrationPattern.none => l.vibrationNone,
    };

/// Tapping a pattern plays it once; "Save" keeps the one selected.
class _VibrationDialog extends StatefulWidget {
  const _VibrationDialog({required this.current, required this.preview});

  final VibrationPattern? current;
  final Future<void> Function(String id) preview;

  @override
  State<_VibrationDialog> createState() => _VibrationDialogState();
}

class _VibrationDialogState extends State<_VibrationDialog> {
  /// A pattern's id; "" is the phone's own vibration.
  late String _selected = widget.current?.id ?? '';

  void _select(String? id) {
    if (id == null) return;
    setState(() => _selected = id);
    // "none" stops a preview that's still playing.
    if (id.isNotEmpty) widget.preview(id).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final AppL10n l = context.l10n;
    return AlertDialog(
      title: Text(l.vibration),
      contentPadding: const EdgeInsets.only(top: 12),
      content: SingleChildScrollView(
        child: RadioGroup<String>(
          groupValue: _selected,
          onChanged: _select,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              RadioListTile<String>(
                value: '',
                title: Text(vibrationLabel(l, null)),
              ),
              for (final VibrationPattern p in VibrationPattern.values)
                RadioListTile<String>(
                  value: p.id,
                  title: Text(vibrationLabel(l, p)),
                ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_selected),
          child: Text(l.save),
        ),
      ],
    );
  }
}
