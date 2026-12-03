import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_phone/app/auth_providers.dart';
import 'package:zerotrust_phone/app/call_comfort.dart';
import 'package:zerotrust_phone/app/history_retention.dart';
import 'package:zerotrust_phone/app/recents_widget.dart';
import 'package:zerotrust_phone/contacts/phone_contact.dart';
import 'package:zerotrust_phone/contacts/vault_contacts.dart';
import 'package:zerotrust_phone/data/phone_items.dart';
import 'package:zerotrust_phone/pages/call_back_sheet.dart';
import 'package:zerotrust_phone/pages/contact_call_settings_page.dart';
import 'package:zerotrust_phone/services/call_backs.dart';
import 'package:zerotrust_phone/services/history_backup.dart';
import 'package:zerotrust_phone/services/tasks_bridge.dart';
import 'package:zerotrust_phone/services/private_calls.dart';
import 'package:zerotrust_phone/services/screening_sync.dart';
import 'package:zerotrust_phone/services/spam_list.dart';
import 'package:zerotrust_phone/services/recordings.dart';
import 'package:zerotrust_phone/pages/dialpad_page.dart';
import 'package:zerotrust_phone/pages/home_page.dart';
import 'package:zerotrust_phone/telecom/telecom.dart';
import 'package:zerotrust_phone/l10n/l10n.dart';
import 'email_links.dart';
import 'package:intl/intl.dart';
import 'package:zerotrust_phone/calendar/meeting_guard.dart';
import 'package:zerotrust_phone/calendar/phone_calendar.dart';
import 'package:zerotrust_phone/services/notes_bridge.dart';

/// Routes between the shared account screens and the dialer.
///
/// Signed out: sign in or create an account. Signed in but locked (cold
/// start, auto-lock): unlock with the account password or biometrics. A new
/// recovery key is always shown, and confirmed, before the vault opens.
class AppGate extends ConsumerStatefulWidget {
  const AppGate({super.key});

  @override
  ConsumerState<AppGate> createState() => _AppGateState();
}

class _AppGateState extends ConsumerState<AppGate> with WidgetsBindingObserver {
  /// Stays on the sign-in screen until it hands back a result, even though
  /// Supabase reports the session a moment earlier.
  late bool _signingIn = ref.read(currentUserProvider) == null;
  UnlockResult? _awaitingRecoveryKey;

  late final Telecom _telecom = ref.read(telecomProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // DIAL and tel: links open the dialpad even while the vault is locked:
    // dialling never waits for an unlock (P6).
    _telecom.listenForDials();
    _telecom.dialRequests.addListener(_onDialRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onDialRequest());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _telecom.dialRequests.removeListener(_onDialRequest);
    super.dispose();
  }

  Future<void> _onDialRequest() async {
    final String? number = await _telecom.consumeDial();
    if (number == null || !mounted) return;
    final String? text = await _telecom.consumeDialText();
    if (!mounted) return;
    _openDialpad(number, text);
  }

  void _openDialpad([String number = '', String? text]) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DialpadPage(initialNumber: number, initialText: text),
        ),
      );

  /// Sign-in and unlock screens get a dialpad button, so a call (including
  /// an emergency call) never needs the password.
  Widget _withDialpad(Widget screen) => Stack(
    children: <Widget>[
      screen,
      PositionedDirectional(
        top: 0,
        start: 0,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: IconButton.filledTonal(
              tooltip: context.l10n.dialpadNoUnlock,
              icon: const Icon(Icons.dialpad),
              onPressed: _openDialpad,
            ),
          ),
        ),
      ),
    ],
  );

  /// A key still waiting behind the recovery-key screen is zeroed when the
  /// app leaves the foreground, so coming back asks for the password.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      final UnlockResult? pending = _awaitingRecoveryKey;
      if (pending != null) {
        pending.dek.fillRange(0, pending.dek.length, 0);
        setState(() => _awaitingRecoveryKey = null);
      }
    }
  }

  Future<void> _onUnlocked(UnlockResult result) async {
    // Phone reads the address book ZT Contacts keeps in the same account,
    // so it also derives the Contacts key while it holds the account key.
    await ref.read(contactsKeyProvider.notifier).deriveFrom(result.dek);
    // And the Tasks key, to add call back tasks (P25).
    await ref.read(tasksKeyProvider.notifier).deriveFrom(result.dek);
    // Calendar to know meetings (P26), read only; Notes to save notes
    // written during calls (P27).
    await ref.read(calendarKeyProvider.notifier).deriveFrom(result.dek);
    await ref.read(notesKeyProvider.notifier).deriveFrom(result.dek);
    if (!mounted) return;
    if (result.newRecoveryKey != null) {
      setState(() {
        _signingIn = false;
        _awaitingRecoveryKey = result;
      });
      return;
    }
    setState(() => _signingIn = false);
    ref
        .read(vaultControllerProvider.notifier)
        .unlock(result.dek, legacyDek: result.legacyDek);
  }

  void _forgotPassword() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          ZtForgotPasswordScreen(redirectTo: EmailLinks.passwordReset),
    ),
  );

  @override
  Widget build(BuildContext context) {
    ref.listen(vaultControllerProvider, (_, VaultState next) {
      // Don't leave a page open over a locked vault.
      if (next is VaultLocked) {
        Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
      }
    });
    ref.listen(currentUserProvider, (_, user) {
      if (user == null) {
        // Screening hashes of the address book go with the account.
        _telecom.clearScreeningContacts().ignore();
        ref.read(vaultControllerProvider.notifier).lock();
        setState(() => _signingIn = true);
      }
    });

    final UnlockResult? pending = _awaitingRecoveryKey;
    if (pending != null) {
      return ZtRecoveryKeyScreen(
        recoveryKey: pending.newRecoveryKey!,
        onDone: () {
          setState(() => _awaitingRecoveryKey = null);
          ref
              .read(vaultControllerProvider.notifier)
              .unlock(pending.dek, legacyDek: pending.legacyDek);
        },
      );
    }

    if (ref.watch(passwordRecoveryProvider)) {
      return ZtResetPasswordScreen(
        onUnlocked: (UnlockResult result) {
          ref.read(passwordRecoveryProvider.notifier).done();
          _onUnlocked(result);
        },
      );
    }

    final user = ref.watch(currentUserProvider);
    if (user == null || _signingIn) {
      return _withDialpad(
        ZtSignInScreen(
          emailRedirectTo: EmailLinks.confirmed,
          onUnlocked: _onUnlocked,
          onForgotPassword: _forgotPassword,
        ),
      );
    }

    if (ref.watch(vaultControllerProvider) is VaultLocked) {
      return _withDialpad(
        ZtUnlockScreen(
          email: user.email,
          onUnlocked: _onUnlocked,
          onSignOut: () => ref.read(accountServiceProvider).signOut(),
          onForgotPassword: _forgotPassword,
        ),
      );
    }

    // Touches count as activity for auto-lock: see ZeroTrustPhoneApp.
    return const _PhoneHome();
  }
}

/// The dialer once unlocked: keeps the Contacts names fresh, hands them to
/// the in-call screen (memory only) and to call screening (keyed hashes),
/// trims and backs up call history, and opens Recents from the missed-call
/// notification.
class _PhoneHome extends ConsumerStatefulWidget {
  const _PhoneHome();

  @override
  ConsumerState<_PhoneHome> createState() => _PhoneHomeState();
}

class _PhoneHomeState extends ConsumerState<_PhoneHome>
    with WidgetsBindingObserver {
  late final Telecom _telecom = ref.read(telecomProvider);
  ScreeningRules? _sentRules;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _telecom.recentsRequests.addListener(_onRecentsRequest);
    _telecom.callBackRequests.addListener(_onCallBackRequest);
    _telecom.contactSettingsRequests.addListener(_onContactSettingsRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    await _onRecentsRequest();
    await _onCallBackRequest();
    await _onContactSettingsRequest();
    // Made default from Android's settings or Phone's own Settings row:
    // the permissions (notifications above all, which the incoming-call
    // card needs) were never asked for.
    if (await _telecom.isDefaultDialer()) {
      await _telecom.requestPermissions();
      ref.invalidate(callAlertsReadyProvider);
    }
    await ref.read(historyRetentionProvider.notifier).apply();
    // P29: hands flip to silence to the Android side as it loads.
    await ref.read(callComfortProvider.notifier).loaded;
    // W11: the widget's switch, and its names while that's on.
    await ref.read(recentsWidgetDetailsProvider.notifier).loaded;
    _syncWidget();
    // P24: the spam rule to the Android side, and a newer list once a week.
    final SpamMode spam = await ref
        .read(spamModeProvider.notifier)
        .loaded
        .then((_) => ref.read(spamModeProvider));
    await _telecom.setSpamMode(spam.name);
    _checkSpamList();
    await _backUp();
  }

  Future<void> _backUp() async {
    try {
      // P23: private contacts' calls go into the vault first.
      await ref.read(privateCallsServiceProvider).collect();
      final int? keepDays = ref.read(historyRetentionProvider);
      if (keepDays != null) {
        await ref
            .read(privateCallsServiceProvider)
            .deleteBefore(DateTime.now().subtract(Duration(days: keepDays)));
      }
      await ref.read(historyBackupProvider).backUp();
      // P25: done reminders tick off their task; the rest are scheduled.
      final List<CallLogEntry> shared = await _telecom.callLog();
      final List<BackedUpCall> private = await ref
          .read(phoneDataProvider)
          .privateCalls();
      await ref
          .read(callBacksServiceProvider)
          .refresh(mergeCalls(shared, private));
      // ZT Tasks writes made offline go out now.
      await ref.read(tasksBridgeProvider).flush();
      // P27: notes written on the call screen move into ZT Notes.
      await _moveCallNotes();
      // P20: transcripts of new recordings, when that's on. Can take a
      // while, so it runs on its own.
      _saveTranscripts();
    } on Object {
      // Locked meanwhile, or offline: the next open tries again.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _telecom.recentsRequests.removeListener(_onRecentsRequest);
    _telecom.callBackRequests.removeListener(_onCallBackRequest);
    _telecom.contactSettingsRequests.removeListener(_onContactSettingsRequest);
    _telecom.clearVaultNames().ignore();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // A call may have ended, or the default app changed, meanwhile.
      ref.invalidate(callLogProvider);
      ref.invalidate(defaultDialerProvider);
      ref.invalidate(callAlertsReadyProvider);
      // "Today" and "now" move on; busy times reach a week ahead.
      _sentMeetings = null;
      _syncMeetings();
      // W11: calls made or missed meanwhile, and "Yesterday" moving on.
      _telecom.refreshRecentsWidget().ignore();
      _checkSpamList();
      _backUp();
    }
  }

  Future<void> _onRecentsRequest() async {
    if (await _telecom.consumeShowRecents() && mounted) {
      Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
      ref.read(homeTabProvider.notifier).show(HomeTab.recents);
    }
  }

  /// "Remind me" on a missed call (P25): pick when.
  Future<void> _onCallBackRequest() async {
    final String? number = await _telecom.consumeCallBackLater();
    if (number == null || !mounted) return;
    Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
    ref.read(homeTabProvider.notifier).show(HomeTab.recents);
    await showCallBackSheet(context, ref, number: number);
  }

  /// ZT Contacts' "Ringtone and vibration" row: that contact's call
  /// settings. Only here, behind the unlocked vault; an id that isn't in
  /// the address book opens nothing.
  Future<void> _onContactSettingsRequest() async {
    final String? id = await _telecom.consumeContactSettings();
    if (id == null || !mounted) return;
    // A contact made a moment ago in ZT Contacts may not be here yet:
    // pull now and wait for it, rather than dropping the request.
    final ContactsMirror mirror;
    try {
      mirror = await ref.read(contactsMirrorProvider.future);
    } on Object {
      return;
    }
    mirror.refresh().ignore();
    final PhoneContact? contact = await awaitContact(mirror.watch(), id);
    if (contact == null || !mounted) return;
    final NavigatorState navigator = Navigator.of(context);
    navigator.popUntil((Route<dynamic> r) => r.isFirst);
    ref.read(homeTabProvider.notifier).show(HomeTab.contacts);
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => ContactCallSettingsPage(contact: contact),
      ),
    );
  }

  Future<void> _moveCallNotes() async {
    final NotesBridge notes = ref.read(notesBridgeProvider);
    final AppL10n l = appL10nFor(ref.read(ztLanguageProvider));
    final String locale = l.localeName;
    await ref.read(pendingCallNotesProvider).moveInto((PendingCallNote n) {
      final String who = n.name.isNotEmpty ? n.name : n.number;
      final String when = DateFormat.yMMMd(locale).add_Hm().format(n.at);
      return notes.add(
        title: l.callNoteTitle(who),
        body: '${n.text}\n\n$when · ${n.number}',
      );
    });
    await notes.flush();
  }

  bool _transcribing = false;

  Future<void> _saveTranscripts() async {
    if (_transcribing) return;
    _transcribing = true;
    try {
      await ref.read(recordingSettingsProvider.notifier).loaded;
      await saveNewTranscripts(
        telecom: _telecom,
        settings: ref.read(recordingSettingsProvider),
        notes: ref.read(notesBridgeProvider),
        l: appL10nFor(ref.read(ztLanguageProvider)),
      );
    } on Object {
      // Locked or offline: the next open tries again.
    } finally {
      _transcribing = false;
    }
  }

  MeetingRules? _sentMeetings;

  /// P26: busy times, the in-a-meeting rule and the call screen's meeting
  /// lines, to the Android side.
  void _syncMeetings() {
    final List<PhoneEvent>? events = ref.read(phoneEventsProvider).value;
    final List<PhoneContact>? contacts = ref.read(phoneContactsProvider).value;
    if (events == null || contacts == null) return;
    final AppL10n l = appL10nFor(ref.read(ztLanguageProvider));
    final MeetingRules rules;
    try {
      rules = MeetingRules.build(
        events: events,
        contacts: contacts,
        guard: ref.read(meetingGuardProvider),
        l10n: l,
        locale: l.localeName,
        now: DateTime.now(),
      );
    } on Object {
      // Date names not loaded yet: the next change or resume sends them.
      return;
    }
    if (rules.same(_sentMeetings)) return;
    _sentMeetings = rules;
    _telecom
        .setMeetings(
          mode: rules.mode.name,
          message: rules.message,
          letRepeatCallersRing: rules.letRepeatCallersRing,
          busy: rules.busy,
          hints: rules.hints,
        )
        .ignore();
  }

  void _checkSpamList() {
    ref
        .read(spamListUpdaterProvider)
        .checkIfDue(ref.read(spamModeProvider))
        .ignore();
  }

  String? _sentWidget;

  /// W11: the Recent calls widget's switch and, while it's on, the names
  /// it shows. Waits for the screening rules, so a private contact's name
  /// never reaches the widget.
  void _syncWidget() {
    final bool on = ref.read(recentsWidgetDetailsProvider);
    Map<String, String> names = const <String, String>{};
    if (on) {
      final ScreeningRules? rules = _sentRules;
      if (rules == null) return;
      names = widgetNames(
        ref.read(contactDirectoryProvider).namesByKey,
        rules.privateKeys,
      );
    }
    final String sent =
        '$on|${(<String>[for (final MapEntry<String, String> e in names.entries) '${e.key}=${e.value}']..sort()).join('\n')}';
    if (sent == _sentWidget) return;
    _sentWidget = sent;
    _telecom.setRecentsWidget(details: on, names: names).ignore();
  }

  void _syncScreening() {
    final List<PhoneContact>? contacts = ref.read(phoneContactsProvider).value;
    final List<ContactCallSettings>? settings = ref
        .read(contactSettingsProvider)
        .value;
    // Wait for the address book and settings, so a half-loaded state never
    // marks every contact as unknown.
    if (contacts == null || settings == null) return;
    final ScreeningRules rules = ScreeningRules.build(
      contacts: contacts,
      settings: settings,
      protection: ref.read(callProtectionProvider),
    );
    if (rules.same(_sentRules)) return;
    _sentRules = rules;
    _telecom
        .setScreening(
          unknownMode: rules.unknownMode,
          blockHidden: rules.blockHidden,
          prefixes: rules.prefixes,
          contactKeys: rules.contactKeys,
          voicemailKeys: rules.voicemailKeys,
          ringtones: rules.ringtones,
          vibrations: rules.vibrations,
          privateKeys: rules.privateKeys,
        )
        // Private contacts may have changed: the widget follows, once the
        // native side has the new rules (its call list filters by them).
        .then((_) => _syncWidget(), onError: (Object _) => _syncWidget())
        .ignore();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(contactDirectoryProvider, (_, ContactDirectory next) {
      _telecom.setVaultNames(next.namesByKey).ignore();
      _syncWidget();
    });
    ref.listen(recentsWidgetDetailsProvider, (_, _) => _syncWidget());
    ref.listen(phoneContactsProvider, (_, _) => _syncScreening());
    ref.listen(contactSettingsProvider, (_, _) => _syncScreening());
    ref.listen(callProtectionProvider, (_, _) => _syncScreening());
    ref.listen(phoneEventsProvider, (_, _) => _syncMeetings());
    ref.listen(phoneContactsProvider, (_, _) => _syncMeetings());
    ref.listen(meetingGuardProvider, (_, _) => _syncMeetings());
    // Phone's own synced store: settings, speed dial, call-history backup.
    ref.watch(ztSyncControllerProvider);
    return const HomePage();
  }
}
