import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_phone/app/history_retention.dart';
import 'package:zerotrust_phone/app/recents_widget.dart';
import 'package:zerotrust_phone/contacts/vault_contacts.dart';
import 'package:zerotrust_phone/data/phone_items.dart';
import 'package:zerotrust_phone/pages/blocked_numbers_page.dart';
import 'package:zerotrust_phone/pages/call_accessibility_page.dart';
import 'package:zerotrust_phone/pages/call_protection_page.dart';
import 'package:zerotrust_phone/pages/history_backup_page.dart';
import 'package:zerotrust_phone/pages/keypad_settings_page.dart';
import 'package:zerotrust_phone/pages/meetings_page.dart';
import 'package:zerotrust_phone/pages/medical_id_page.dart';
import 'package:zerotrust_phone/pages/my_card_page.dart';
import 'package:zerotrust_phone/pages/quick_replies_page.dart';
import 'package:zerotrust_phone/pages/recordings_page.dart';
import 'package:zerotrust_phone/pages/sim_picker.dart';
import 'package:zerotrust_phone/pages/speed_dial_page.dart';
import 'package:zerotrust_phone/telecom/telecom.dart';
import 'package:zerotrust_phone/l10n/l10n.dart';

/// The shared Zero-Trust settings screen, with Phone's own rows.
class PhoneSettingsPage extends ConsumerWidget {
  const PhoneSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ZtSettingsPage(
      showSyncStatus: false,
      onSignedOut: () =>
          Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst),
      privacyPolicyUrl: Uri.parse('https://zerotrust.bz/privacy/'),
      termsUrl: Uri.parse('https://zerotrust.bz/terms/'),
      supportUrl: Uri.parse('https://zerotrust.bz/support/'),
      onOpenUrl: (Uri url) =>
          launchUrl(url, mode: LaunchMode.externalApplication),
      groups: groups(context, ref),
    );
  }

  /// Phone's own settings, sorted into the groups the settings home lists.
  /// Blocked numbers and speed dial are lists, kept in the home screen's
  /// menu; the settings search still finds them.
  List<ZtSettingsGroup> groups(BuildContext context, WidgetRef ref) {
    final AppL10n l = context.l10n;
    final bool isDefault = ref.watch(defaultDialerProvider).value ?? false;
    final int? keepDays = ref.watch(historyRetentionProvider);
    final CallProtection protection = ref.watch(callProtectionProvider);
    final int contactCount =
        ref.watch(phoneContactsProvider).value?.length ?? 0;

    void push(Widget page) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));

    return <ZtSettingsGroup>[
      ZtSettingsGroup(
        id: 'calls',
        icon: Icons.call_outlined,
        title: l.groupCalls,
        summary: isDefault ? l.summaryDefaultApp : l.summaryNotDefaultApp,
        rows: <ZtSettingsRow>[
          ZtSettingsRow.tile(
            ListTile(
              leading: const Icon(Icons.phone_android_outlined),
              title: Text(l.defaultPhoneApp),
              subtitle: Text(
                isDefault ? l.defaultPhoneAppOn : l.defaultPhoneAppOff,
              ),
              onTap: isDefault
                  ? null
                  : () async {
                      final Telecom telecom = ref.read(telecomProvider);
                      if (await telecom.requestDefaultDialer()) {
                        await telecom.requestPermissions();
                      }
                      ref.invalidate(defaultDialerProvider);
                    },
            ),
            keywords: _words(l.kwDefaultApp),
          ),
          ZtSettingsRow.tile(
            ListTile(
              leading: const Icon(Icons.dialpad),
              title: Text(l.keypadAndHandling),
              subtitle: Text(l.keypadAndHandlingBody),
              onTap: () => push(const KeypadSettingsPage()),
            ),
            keywords: _words(l.kwKeypad),
          ),
          ZtSettingsRow.tile(
            ListTile(
              leading: const Icon(Icons.message_outlined),
              title: Text(l.quickReplies),
              subtitle: Text(l.quickRepliesBody),
              onTap: () => push(const QuickRepliesPage()),
            ),
            keywords: _words(l.kwQuickReplies),
          ),
          ZtSettingsRow.tile(
            ListTile(
              leading: const Icon(Icons.sim_card_outlined),
              title: Text(l.simPerNumber),
              subtitle: Text(l.simPerNumberShort),
              onTap: () => push(const SimChoicesPage()),
            ),
            keywords: _words(l.kwSim),
          ),
          ZtSettingsRow.tile(
            ListTile(
              leading: const Icon(Icons.rtt),
              title: Text(l.callAccessibility),
              subtitle: Text(l.callAccessibilityBody),
              onTap: () => push(const CallAccessibilityPage()),
            ),
            keywords: _words(l.kwAccessibility),
          ),
          ZtSettingsRow.tile(
            ListTile(
              leading: const Icon(Icons.voicemail),
              title: Text(l.voicemail),
              subtitle: Text(l.voicemailBody),
              onTap: () => ref.read(telecomProvider).voicemailSettings(),
            ),
          ),
          ZtSettingsRow.tile(
            ListTile(
              leading: const Icon(Icons.contact_page_outlined),
              title: Text(l.myCard),
              subtitle: Text(l.myCardShort),
              onTap: () => push(const MyCardPage()),
            ),
            keywords: _words(l.kwMyCard),
          ),
          ZtSettingsRow.tile(
            ListTile(
              leading: const Icon(Icons.medical_information_outlined),
              title: Text(l.medicalId),
              subtitle: Text(l.medicalIdShort),
              onTap: () => push(const MedicalIdPage()),
            ),
            keywords: _words(l.kwMedicalId),
          ),
          ZtSettingsRow.elsewhere(
            title: l.speedDial,
            keywords: _words(l.kwSpeedDial),
            onOpen: () => push(const SpeedDialPage()),
          ),
        ],
      ),
      ZtSettingsGroup(
        id: 'protection',
        icon: Icons.shield_outlined,
        title: l.groupProtection,
        summary: _protectionShort(protection),
        rows: <ZtSettingsRow>[
          ZtSettingsRow.tile(
            ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: Text(l.callProtection),
              subtitle: Text(_protectionSummary(protection)),
              onTap: () => push(const CallProtectionPage()),
            ),
            keywords: _words(l.kwProtection),
          ),
          ZtSettingsRow.tile(
            ListTile(
              leading: const Icon(Icons.do_not_disturb_on_outlined),
              title: Text(l.dndStarred),
              subtitle: Text(l.dndStarredBody),
            ),
            keywords: _words(l.kwDnd),
          ),
          ZtSettingsRow.elsewhere(
            title: l.blockedNumbers,
            keywords: _words(l.kwBlocked),
            onOpen: () => push(const BlockedNumbersPage()),
          ),
        ],
      ),
      ZtSettingsGroup(
        id: 'history',
        icon: Icons.history,
        title: l.groupHistory,
        summary: l.summaryHistory(HistoryRetention.label(keepDays)),
        rows: <ZtSettingsRow>[
          ZtSettingsRow.tile(
            ListTile(
              leading: const Icon(Icons.auto_delete_outlined),
              title: Text(l.keepCallHistory),
              subtitle: Text(HistoryRetention.label(keepDays)),
              onTap: () => _pickRetention(context, ref, keepDays),
            ),
            keywords: _words(l.kwHistory),
          ),
          ZtSettingsRow.tile(
            ListTile(
              leading: const Icon(Icons.cloud_sync_outlined),
              title: Text(l.callHistoryBackup),
              subtitle: Text(protection.backupHistory ? l.backupOn : l.off),
              onTap: () => push(const HistoryBackupPage()),
            ),
            keywords: _words(l.kwHistoryBackup),
          ),
          ZtSettingsRow.tile(
            ListTile(
              key: const ValueKey<String>('recordings-row'),
              leading: const Icon(Icons.graphic_eq),
              title: Text(l.recordingsAndVoicemail),
              subtitle: Text(l.recordingsAndVoicemailShort),
              onTap: () => push(const RecordingsPage()),
            ),
            keywords: _words(l.kwRecordings),
          ),
          ZtSettingsRow.tile(
            // W11: off by default, like every Zero-Trust widget.
            SwitchListTile(
              key: const ValueKey<String>('recents-widget-details'),
              secondary: const Icon(Icons.widgets_outlined),
              title: Text(l.widgetDetails),
              subtitle: Text(l.widgetDetailsBody),
              isThreeLine: true,
              value: ref.watch(recentsWidgetDetailsProvider),
              onChanged: (bool on) =>
                  ref.read(recentsWidgetDetailsProvider.notifier).set(on),
            ),
            keywords: _words(l.kwWidget),
          ),
        ],
      ),
      ZtSettingsGroup(
        id: 'connected',
        icon: Icons.hub_outlined,
        title: l.groupConnected,
        summary: l.summaryContacts(contactCount),
        rows: <ZtSettingsRow>[
          ZtSettingsRow.tile(
            ListTile(
              leading: const Icon(Icons.contacts_outlined),
              title: Text(l.namesFromContacts),
              subtitle: Text(l.namesFromContactsBody(contactCount)),
              onTap: () async {
                final ContactsMirror? mirror = ref
                    .read(contactsMirrorProvider)
                    .value;
                await mirror?.refresh();
              },
            ),
            keywords: _words(l.kwContacts),
          ),
          ZtSettingsRow.tile(
            ListTile(
              leading: const Icon(Icons.event_outlined),
              title: Text(l.calendarAndCalls),
              subtitle: Text(l.calendarAndCallsShort),
              onTap: () => push(const MeetingsPage()),
            ),
            keywords: _words(l.kwCalendar),
          ),
        ],
      ),
    ];
  }

  static List<String> _words(String s) => s.split(' ');

  /// The protection in a few words, for the settings home.
  static String _protectionShort(CallProtection p) {
    final bool on =
        p.unknownCallers != UnknownCallers.ring ||
        p.blockHidden ||
        p.blockedPrefixes.isNotEmpty;
    return on ? _protectionSummary(p) : currentL10n.off;
  }

  static String _protectionSummary(CallProtection p) {
    final AppL10n l = currentL10n;
    final List<String> parts = <String>[
      if (p.unknownCallers != UnknownCallers.ring)
        p.unknownCallers == UnknownCallers.silence
            ? l.unknownSilenced
            : l.unknownToVoicemail,
      if (p.blockHidden) l.hiddenBlocked,
      if (p.blockedPrefixes.isNotEmpty)
        l.prefixesBlocked(p.blockedPrefixes.length),
    ];
    if (parts.isEmpty) {
      return l.protectionOff;
    }
    final String s = parts.join(', ');
    return s[0].toUpperCase() + s.substring(1);
  }

  Future<void> _pickRetention(
    BuildContext context,
    WidgetRef ref,
    int? current,
  ) async {
    final int? picked = await showDialog<int>(
      context: context,
      builder: (BuildContext d) => SimpleDialog(
        title: Text(d.l10n.keepCallHistory),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(d.l10n.retentionBody),
          ),
          RadioGroup<int>(
            groupValue: current ?? 0,
            onChanged: (int? v) => Navigator.of(d).pop(v),
            child: Column(
              children: <Widget>[
                for (final int? days in HistoryRetention.choices)
                  RadioListTile<int>(
                    value: days ?? 0,
                    title: Text(HistoryRetention.label(days)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (picked == null) return;
    await ref
        .read(historyRetentionProvider.notifier)
        .set(picked == 0 ? null : picked);
  }
}
