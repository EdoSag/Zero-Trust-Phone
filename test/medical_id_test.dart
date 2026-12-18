import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_phone/l10n/l10n.dart';
import 'package:zerotrust_phone/pages/medical_id_lock_screen.dart';
import 'package:zerotrust_phone/pages/medical_id_page.dart';
import 'package:zerotrust_phone/services/medical_id.dart';
import 'package:zerotrust_phone/telecom/telecom.dart';

/// A card exactly as ZT Meds' "Share with ZT Phone" screen writes it.
final String danaCard = jsonEncode(<String, Object?>{
  'v': 1,
  'person': 'Dana Levi',
  'born': '1990-05-04',
  'bloodType': 'A+',
  'allergies': <String>['Penicillin', 'Peanuts'],
  'conditions': <String>['Type 2 diabetes'],
  'medicines': <String>['Metformin 1 tablet: every day at 08:00'],
  'notes': 'Has a pacemaker',
  'contacts': <Map<String, String>>[
    <String, String>{'name': 'Yossi', 'phone': '050-1234567'},
    <String, String>{'name': '', 'phone': '052-7654321'},
  ],
  'at': '2026-12-09T10:00:00.000Z',
  'somethingNewer': true,
});

class _Telecom extends Telecom {
  bool medsInstalled = true;
  String? answer;
  bool notificationsOn = true;
  final List<bool> notice = <bool>[];
  int alertsFixed = 0;

  @override
  Future<bool> medicalIdSource() async => medsInstalled;

  @override
  Future<String?> requestMedicalId() async => answer;

  @override
  Future<bool> setMedicalIdNotice(bool on) async {
    notice.add(on);
    return !on || notificationsOn;
  }

  @override
  Future<bool> medicalIdNoticeShown() async => notificationsOn;

  @override
  Future<void> openMedicalIdNoticeSettings() async => alertsFixed++;
}

class _Actions extends MedicalIdScreenActions {
  final List<String> called = <String>[];
  int closed = 0;

  @override
  Future<void> call(String number) async => called.add(number);

  @override
  Future<void> close() async => closed++;
}

void main() {
  late InMemoryPreferencesStore prefs;
  late _Telecom telecom;
  late _Actions actions;

  setUp(() {
    prefs = InMemoryPreferencesStore();
    telecom = _Telecom();
    actions = _Actions();
  });

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    String locale = 'en',
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        retry: (int count, Object error) => null,
        overrides: [
          ztPreferencesStoreProvider.overrideWithValue(prefs),
          telecomProvider.overrideWithValue(telecom),
          medicalIdScreenActionsProvider.overrideWithValue(actions),
        ],
        child: MaterialApp(
          theme: ZtTheme.dark(accent: const Color(0xFF8B5CF6)),
          locale: Locale(locale),
          supportedLocales: ZtLanguages.supported,
          localizationsDelegates: const <LocalizationsDelegate<Object>>[
            AppL10n.delegate,
            ...ZtLanguages.delegates,
          ],
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('the card ZT Meds hands over', () {
    test('is read whole; unknown keys and contacts without a number are '
        'dropped', () {
      final MedicalIdCard card = MedicalIdCard.parse(danaCard)!;
      expect(card.person, 'Dana Levi');
      expect(card.born, DateTime(1990, 5, 4));
      expect(card.bloodType, 'A+');
      expect(card.allergies, <String>['Penicillin', 'Peanuts']);
      expect(card.conditions, <String>['Type 2 diabetes']);
      expect(card.medicines.single, startsWith('Metformin'));
      expect(card.notes, 'Has a pacemaker');
      expect(card.contacts.map((EmergencyContact c) => c.phone), <String>[
        '050-1234567',
        '052-7654321',
      ]);
      expect(card.at, DateTime.utc(2026, 12, 9, 10));
      final MedicalIdCard noPhone = MedicalIdCard.parse(
        '{"contacts":[{"name":"A","phone":" "},"x",7]}',
      )!;
      expect(noPhone.contacts, isEmpty);
    });

    test('anything that is not a card is refused, never thrown', () {
      for (final String? raw in <String?>[
        null,
        '',
        'hello',
        '[1,2]',
        '"text"',
        '{"allergies":',
      ]) {
        expect(MedicalIdCard.parse(raw), isNull, reason: '$raw');
      }
      // Wrong types inside a card don't break it.
      final MedicalIdCard odd = MedicalIdCard.parse(
        '{"person":5,"allergies":"x","contacts":{},"born":"soon","at":3}',
      )!;
      expect(odd.person, '');
      expect(odd.allergies, isEmpty);
      expect(odd.contacts, isEmpty);
      expect(odd.born, isNull);
      expect(odd.at, isNull);
    });
  });

  group('Settings > Medical ID', () {
    testWidgets('gets the card from ZT Meds, keeps it for the lock screen '
        'and turns the notice on', (WidgetTester tester) async {
      telecom.answer = danaCard;
      await pump(tester, const MedicalIdPage());
      expect(find.text('Get from ZT Meds'), findsOneWidget);
      expect(find.text('Dana Levi'), findsNothing);
      // A full-width button under the explanation, on the screen.
      final Rect get = tester.getRect(
        find.byKey(const ValueKey<String>('medical-id-get')),
      );
      expect(get.width, 412 - 32);
      expect(
        get.top,
        greaterThan(tester.getRect(find.textContaining('emergency')).bottom),
      );

      await tester.tap(find.byKey(const ValueKey<String>('medical-id-get')));
      await tester.pumpAndSettle();
      expect(prefs.values[MedicalId.cardKey], danaCard);
      expect(telecom.notice, <bool>[true]);
      expect(find.text('Update from ZT Meds'), findsOneWidget);
      expect(find.text('Dana Levi'), findsOneWidget);
      expect(find.text('Penicillin'), findsOneWidget);
      expect(find.text('Has a pacemaker'), findsOneWidget);
      expect(find.text('Yossi'), findsOneWidget);
      expect(find.textContaining('Updated'), findsOneWidget);
      // Allergies come first, contacts last, the remove button under all.
      final double allergies = tester.getTopLeft(find.text('Allergies')).dy;
      final double contacts = tester
          .getTopLeft(find.text('Emergency contacts'))
          .dy;
      final Rect remove = tester.getRect(
        find.byKey(const ValueKey<String>('medical-id-remove')),
      );
      expect(allergies, lessThan(contacts));
      expect(remove.top, greaterThan(contacts));
      expect(remove.width, 412 - 32);
      expect(remove.bottom, lessThan(1600));
      // In settings the contacts are shown, not called.
      expect(find.byIcon(Icons.call), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the lock screen switch turns the notice off and on; a '
        'blocked notice says so; Remove takes the card off the phone', (
      WidgetTester tester,
    ) async {
      prefs.values[MedicalId.cardKey] = danaCard;
      await pump(tester, const MedicalIdPage());
      final Finder toggle = find.byKey(
        const ValueKey<String>('medical-id-lock-screen'),
      );
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(find.textContaining('Notifications are off'), findsNothing);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(telecom.notice, <bool>[false]);
      expect(prefs.values[MedicalId.lockScreenKey], '0');
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

      telecom.notificationsOn = false;
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(telecom.notice, <bool>[false, true]);
      expect(find.textContaining('Notifications are off'), findsOneWidget);
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      expect(telecom.alertsFixed, 1);

      final Finder remove = find.byKey(
        const ValueKey<String>('medical-id-remove'),
      );
      await tester.ensureVisible(remove);
      await tester.pumpAndSettle();
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(prefs.values[MedicalId.cardKey], '');
      expect(telecom.notice.last, isFalse);
      expect(find.text('Dana Levi'), findsNothing);
      expect(find.text('Get from ZT Meds'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('going back in ZT Meds, or a wrong answer, keeps the card '
        'that was there; without ZT Meds the button is off', (
      WidgetTester tester,
    ) async {
      prefs.values[MedicalId.cardKey] = danaCard;
      telecom.answer = 'not a card';
      await pump(tester, const MedicalIdPage());
      await tester.tap(find.byKey(const ValueKey<String>('medical-id-get')));
      await tester.pumpAndSettle();
      expect(prefs.values[MedicalId.cardKey], danaCard);
      expect(telecom.notice, isEmpty);
      expect(find.text('Dana Levi'), findsOneWidget);

      telecom.medsInstalled = false;
      await pump(tester, const MedicalIdPage());
      expect(find.textContaining('Install ZT Meds'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey<String>('medical-id-get')),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('in Hebrew, right to left, nothing overflows', (
      WidgetTester tester,
    ) async {
      prefs.values[MedicalId.cardKey] = danaCard;
      await pump(tester, const MedicalIdPage(), locale: 'he');
      expect(find.text('כרטיס רפואי'), findsOneWidget);
      expect(find.text('אלרגיות'), findsOneWidget);
      expect(find.text('אנשי קשר לחירום'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the card over the lock screen', () {
    testWidgets('shows the kept card and calls an emergency contact', (
      WidgetTester tester,
    ) async {
      prefs.values[MedicalId.cardKey] = danaCard;
      await pump(tester, const MedicalIdLockScreen());
      expect(find.text('Medical ID'), findsOneWidget);
      expect(find.text('Dana Levi'), findsOneWidget);
      expect(find.textContaining('Born'), findsOneWidget);
      expect(find.text('Peanuts'), findsOneWidget);
      expect(find.textContaining('Metformin'), findsOneWidget);
      expect(find.textContaining('A+'), findsOneWidget);
      // Nothing of the settings page: no update, switch or remove here.
      expect(find.text('Update from ZT Meds'), findsNothing);
      expect(find.byType(SwitchListTile), findsNothing);
      expect(find.text('Remove from this phone'), findsNothing);
      // One call button per contact, at the end of its row.
      expect(find.byIcon(Icons.call), findsNWidgets(2));
      final Rect row = tester.getRect(
        find.byKey(const ValueKey<String>('medical-contact-050-1234567')),
      );
      final Rect button = tester.getRect(find.byIcon(Icons.call).first);
      expect(button.left, greaterThan(300));
      expect(button.center.dy, closeTo(row.center.dy, 1));

      await tester.tap(find.byIcon(Icons.call).first);
      await tester.tap(find.textContaining('052-7654321'));
      expect(actions.called, <String>['050-1234567', '052-7654321']);
      await tester.tap(find.byKey(const ValueKey<String>('medical-id-close')));
      expect(actions.closed, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('with no card on the phone, says so', (
      WidgetTester tester,
    ) async {
      await pump(tester, const MedicalIdLockScreen());
      expect(find.text('There is no Medical ID on this phone'), findsOneWidget);
      expect(find.byIcon(Icons.call), findsNothing);
    });
  });
}
