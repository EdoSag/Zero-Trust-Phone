import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_phone/app/phone_config.dart';
import 'package:zerotrust_phone/contacts/phone_contact.dart';
import 'package:zerotrust_phone/contacts/vault_contacts.dart';
import 'package:zerotrust_phone/data/phone_items.dart';
import 'package:zerotrust_phone/l10n/l10n.dart';
import 'package:zerotrust_phone/pages/contact_call_settings_page.dart';
import 'package:zerotrust_phone/services/screening_sync.dart';
import 'package:zerotrust_phone/services/vibration_patterns.dart';
import 'package:zerotrust_phone/telecom/telecom.dart';
import 'package:zerotrust_phone/util/phone_numbers.dart';

class FakePhoneData extends PhoneData {
  FakePhoneData(super.ref);
  final List<ContactCallSettings> saved = <ContactCallSettings>[];

  @override
  Future<void> saveContactSettings(ContactCallSettings s) async => saved.add(s);
}

/// A contact's own vibration pattern: saved with the contact, sent to the
/// Android side by number, and picked on the contact's settings page.
void main() {
  const PhoneContact dana = PhoneContact(
    id: 'dana',
    name: 'Dana Cohen',
    phones: <String>['+972541234567', '03-555-0100'],
  );

  test('the pattern is saved with the contact and survives a round trip', () {
    const ContactCallSettings s = ContactCallSettings(
      contactId: 'dana',
      vibration: 'heartbeat',
    );
    expect(s.isEmpty, isFalse);
    final Map<String, Object?> json = contactSettingsCollection.toJson(s);
    expect(json['vibration'], 'heartbeat');
    final ContactCallSettings back = contactSettingsCollection.fromJson(
      'dana',
      json,
      DateTime(2026),
    );
    expect(back.vibration, 'heartbeat');
    expect(back.copyWith(vibration: () => null).isEmpty, isTrue);

    // Settings saved before there were patterns read as "the phone's".
    final ContactCallSettings old = contactSettingsCollection.fromJson(
      'dana',
      <String, Object?>{'ringtone': 'content://tone/1'},
      DateTime(2026),
    );
    expect(old.vibration, isNull);
    expect(
      contactSettingsCollection.toJson(old).containsKey('vibration'),
      isFalse,
    );
  });

  test('an id from a newer version reads as the phone\'s own vibration', () {
    expect(VibrationPattern.of('heartbeat'), VibrationPattern.heartbeat);
    expect(VibrationPattern.of('none'), VibrationPattern.none);
    expect(VibrationPattern.of('morse'), isNull);
    expect(VibrationPattern.of(null), isNull);
  });

  test('every number of the contact carries the pattern to Android', () {
    ScreeningRules build(String? vibration) => ScreeningRules.build(
      contacts: const <PhoneContact>[
        dana,
        PhoneContact(id: 'bob', name: 'Bob', phones: <String>['07700 900456']),
      ],
      settings: <ContactCallSettings>[
        ContactCallSettings(contactId: 'dana', vibration: vibration),
      ],
      protection: const CallProtection(),
    );
    final ScreeningRules rules = build('rapid');
    expect(rules.vibrations, <String, String>{
      PhoneNumbers.lookupKey('+972541234567'): 'rapid',
      PhoneNumbers.lookupKey('03-555-0100'): 'rapid',
    });
    expect(rules.ringtones, isEmpty);
    // A changed pattern is sent again; the same one isn't.
    expect(rules.same(build('rapid')), isTrue);
    expect(rules.same(build('long')), isFalse);
    expect(rules.same(build(null)), isFalse);
  });

  group('opened from ZT Contacts', () {
    const PhoneContact bob = PhoneContact(
      id: 'bob',
      name: 'Bob',
      phones: <String>['07700 900456'],
    );

    test('a contact already in the address book is found at once', () async {
      final PhoneContact? found = await awaitContact(
        Stream<List<PhoneContact>>.value(const <PhoneContact>[bob, dana]),
        'dana',
      );
      expect(found?.name, 'Dana Cohen');
    });

    test('a contact just made there is waited for', () async {
      final StreamController<List<PhoneContact>> lists =
          StreamController<List<PhoneContact>>();
      final Future<PhoneContact?> found = awaitContact(lists.stream, 'dana');
      lists.add(const <PhoneContact>[bob]); // Before the pull.
      await Future<void>.delayed(Duration.zero);
      lists.add(const <PhoneContact>[bob, dana]); // After it.
      expect((await found)?.id, 'dana');
      expect(lists.hasListener, isFalse);
      await lists.close();
    });

    test('an id that never arrives opens nothing', () async {
      final StreamController<List<PhoneContact>> lists =
          StreamController<List<PhoneContact>>();
      lists.add(const <PhoneContact>[bob]);
      expect(
        await awaitContact(
          lists.stream,
          'nobody',
          wait: const Duration(milliseconds: 50),
        ),
        isNull,
      );
      // The wait is over: the address book is no longer watched.
      expect(lists.hasListener, isFalse);
      await lists.close();
      // The address book closing (vault locked) ends the wait too.
      expect(
        await awaitContact(
          Stream<List<PhoneContact>>.value(const <PhoneContact>[bob]),
          'nobody',
        ),
        isNull,
      );
    });
  });

  group('the settings page', () {
    late FakePhoneData data;
    late List<MethodCall> calls;

    Future<void> pump(
      WidgetTester tester, {
      ContactCallSettings? settings,
      Locale locale = ZtLanguages.english,
    }) async {
      calls = <MethodCall>[];
      const MethodChannel channel = MethodChannel('zt_phone/telecom_test');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        MethodCall call,
      ) async {
        calls.add(call);
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      await tester.binding.setSurfaceSize(const Size(400, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ztAppConfigProvider.overrideWithValue(phoneAppConfig),
            ztPreferencesStoreProvider.overrideWithValue(
              InMemoryPreferencesStore(),
            ),
            telecomProvider.overrideWith((ref) => Telecom(channel)),
            phoneDataProvider.overrideWith((ref) => data = FakePhoneData(ref)),
            contactSettingsProvider.overrideWith(
              (ref) => Stream<List<ContactCallSettings>>.value(
                <ContactCallSettings>[?settings],
              ),
            ),
            phoneAccountsProvider.overrideWith(
              (ref) async => const <PhoneAccount>[],
            ),
          ],
          child: ZtThemeBuilder(
            builder:
                (_, ThemeData theme, ThemeData darkTheme, ThemeMode mode) =>
                    MaterialApp(
                      theme: theme,
                      darkTheme: darkTheme,
                      themeMode: mode,
                      locale: locale,
                      supportedLocales: ZtLanguages.supported,
                      localizationsDelegates:
                          const <LocalizationsDelegate<Object>>[
                            AppL10n.delegate,
                            ...ZtLanguages.delegates,
                          ],
                      home: const ContactCallSettingsPage(contact: dana),
                    ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows the phone\'s vibration under the ringtone row', (
      WidgetTester tester,
    ) async {
      await pump(tester);
      expect(find.text('Vibration'), findsOneWidget);
      expect(find.text('The phone\'s vibration'), findsOneWidget);
      // Right under "Ringtone", above the voicemail switch, fully on screen.
      final double ringtone = tester.getTopLeft(find.text('Ringtone')).dy;
      final double vibration = tester.getTopLeft(find.text('Vibration')).dy;
      final double voicemail = tester
          .getTopLeft(find.text('Send calls to voicemail'))
          .dy;
      expect(vibration, greaterThan(ringtone));
      expect(vibration, lessThan(voicemail));
      expect(tester.getRect(find.text('Vibration')).right, lessThan(400));
    });

    testWidgets('tapping a pattern plays it; Save keeps it', (
      WidgetTester tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('Vibration'));
      await tester.pumpAndSettle();
      for (final String name in <String>[
        'The phone\'s vibration',
        'Short pulses',
        'Long pulses',
        'Heartbeat',
        'Rapid',
        'No vibration',
      ]) {
        expect(find.text(name), findsWidgets, reason: name);
      }
      // Both buttons are inside the dialog and on screen.
      final Rect save = tester.getRect(find.text('Save'));
      final Rect cancel = tester.getRect(find.text('Cancel'));
      expect(save.right, lessThan(400));
      expect(cancel.left, greaterThan(0));
      expect(save.width, lessThan(200));

      await tester.tap(find.text('Heartbeat'));
      await tester.pumpAndSettle();
      expect(calls.single.method, 'previewVibration');
      expect(
        (calls.single.arguments as Map<Object?, Object?>)['id'],
        'heartbeat',
      );
      expect(data.saved, isEmpty); // Not saved until "Save".

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(data.saved.single.vibration, 'heartbeat');
      expect(data.saved.single.contactId, 'dana');
    });

    testWidgets('Cancel keeps what was there; the phone\'s own clears it', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        settings: const ContactCallSettings(
          contactId: 'dana',
          vibration: 'rapid',
          ringtone: 'content://tone/1',
          ringtoneTitle: 'Chimes',
        ),
      );
      expect(find.text('Rapid'), findsOneWidget);
      await tester.tap(find.text('Vibration'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No vibration'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(data.saved, isEmpty);

      await tester.tap(find.text('Vibration'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('The phone\'s vibration'));
      await tester.pumpAndSettle();
      // The phone's own vibration has nothing of ours to play.
      expect(
        calls.where((MethodCall c) => c.method == 'previewVibration').length,
        1,
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(data.saved.single.vibration, isNull);
      expect(data.saved.single.ringtone, 'content://tone/1'); // Untouched.
    });

    testWidgets('Hebrew: the row and the patterns are translated', (
      WidgetTester tester,
    ) async {
      await pump(tester, locale: ZtLanguages.hebrew);
      expect(find.text('רטט'), findsOneWidget);
      expect(find.text('הרטט של הטלפון'), findsOneWidget);
      await tester.tap(find.text('רטט'));
      await tester.pumpAndSettle();
      expect(find.text('דופק לב'), findsOneWidget);
      expect(find.text('ללא רטט'), findsOneWidget);
    });
  });
}
