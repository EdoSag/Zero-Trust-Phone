import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zt_suite_items/zt_suite_items.dart';
import 'package:zerotrust_phone/app/phone_config.dart';
import 'package:zerotrust_phone/calendar/phone_calendar.dart';
import 'package:zerotrust_phone/contacts/phone_contact.dart';
import 'package:zerotrust_phone/data/phone_items.dart';
import 'package:zerotrust_phone/l10n/l10n.dart';
import 'package:zerotrust_phone/pages/call_actions.dart';
import 'package:zerotrust_phone/pages/contact_call_settings_page.dart';
import 'package:zerotrust_phone/telecom/telecom.dart';

class FakePhoneData extends PhoneData {
  FakePhoneData(super.ref);
  final List<ContactCallSettings> saved = <ContactCallSettings>[];

  @override
  Future<void> saveContactSettings(ContactCallSettings s) async => saved.add(s);
}

/// A contact's default number and email: the number a tap calls and the
/// address "Send an email" writes to, when they have several.
void main() {
  const PhoneContact dana = PhoneContact(
    id: 'dana',
    name: 'Dana Cohen',
    phones: <String>['+972541234567', '03-555-0100', '08-600-0200'],
    emails: <String>['dana@home.example', 'Dana.Cohen@Work.example'],
  );

  group('choosing the default', () {
    test('with none chosen, the first number and address are used', () {
      expect(dana.callNumber(null), '+972541234567');
      expect(dana.emailAddress(null), 'dana@home.example');
      expect(dana.phonesDefaultFirst(null), dana.phones);
      expect(dana.emailsDefaultFirst(null), dana.emails);
    });

    test('the chosen one is used, however it is spelled', () {
      // As saved, and in another spelling of the same number.
      expect(dana.callNumber('03-555-0100'), '03-555-0100');
      expect(dana.callNumber('03 555 0100'), '03-555-0100');
      expect(dana.phonesDefaultFirst('08-600-0200'), <String>[
        '08-600-0200',
        '+972541234567',
        '03-555-0100',
      ]);
      expect(
        dana.emailAddress(' dana.cohen@work.example '),
        'Dana.Cohen@Work.example',
      );
      expect(dana.emailsDefaultFirst('dana.cohen@work.example'), <String>[
        'Dana.Cohen@Work.example',
        'dana@home.example',
      ]);
    });

    test('the number saved wins over another one sharing its digits', () {
      const PhoneContact office = PhoneContact(
        id: 'o',
        name: 'Office',
        phones: <String>['03-555-0100,,123', '03-555-0100,,456'],
      );
      expect(office.callNumber('03-555-0100,,456'), '03-555-0100,,456');
      expect(
        office.phonesDefaultFirst('03-555-0100,,456').first,
        '03-555-0100,,456',
      );
    });

    test('one removed in ZT Contacts falls back to the first', () {
      expect(dana.callNumber('050-999-9999'), '+972541234567');
      expect(dana.emailAddress('old@example.com'), 'dana@home.example');
    });

    test('a contact without numbers or addresses has none', () {
      const PhoneContact bare = PhoneContact(
        id: 'b',
        name: 'B',
        phones: <String>[],
      );
      expect(bare.callNumber('03-555-0100'), isNull);
      expect(bare.emailAddress('a@b.example'), isNull);
      expect(bare.emailsDefaultFirst(null), isEmpty);
    });

    test('email addresses come from the ZT Contacts item', () {
      final PhoneContact? c = PhoneContact.fromItem('x', <String, Object?>{
        'kind': 'contact',
        'displayName': 'Avi',
        'phones': <String>['0541112222'],
        'emails': <String>['avi@example.com', 'avi@work.example'],
      });
      expect(c?.emails, <String>['avi@example.com', 'avi@work.example']);
    });
  });

  test('the defaults are saved with the contact and survive a round trip', () {
    const ContactCallSettings s = ContactCallSettings(
      contactId: 'dana',
      defaultPhone: '03-555-0100',
      defaultEmail: 'dana@home.example',
    );
    expect(s.isEmpty, isFalse);
    final Map<String, Object?> json = contactSettingsCollection.toJson(s);
    final ContactCallSettings back = contactSettingsCollection.fromJson(
      'dana',
      json,
      DateTime(2026),
    );
    expect(back.defaultPhone, '03-555-0100');
    expect(back.defaultEmail, 'dana@home.example');
    expect(
      back.copyWith(defaultPhone: () => null, defaultEmail: () => null).isEmpty,
      isTrue,
    );
    // Settings saved before defaults existed have none, and keep none.
    final ContactCallSettings old = contactSettingsCollection.fromJson(
      'dana',
      <String, Object?>{'toVoicemail': true},
      DateTime(2026),
    );
    expect(old.defaultPhone, isNull);
    expect(old.defaultEmail, isNull);
    expect(
      contactSettingsCollection.toJson(old).containsKey('defaultPhone'),
      isFalse,
    );
  });

  group('on screen', () {
    late FakePhoneData data;
    late List<MethodCall> launched;

    Future<void> pump(
      WidgetTester tester,
      Widget home, {
      ContactCallSettings? settings,
      Locale locale = ZtLanguages.english,
    }) async {
      launched = <MethodCall>[];
      const MethodChannel telecom = MethodChannel('zt_phone/telecom_test');
      const MethodChannel urls = MethodChannel(
        'plugins.flutter.io/url_launcher',
      );
      final TestDefaultBinaryMessenger messenger =
          tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(telecom, (MethodCall _) async => null);
      messenger.setMockMethodCallHandler(urls, (MethodCall call) async {
        launched.add(call);
        return true;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(telecom, null);
        messenger.setMockMethodCallHandler(urls, null);
      });
      await tester.binding.setSurfaceSize(const Size(400, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ztAppConfigProvider.overrideWithValue(phoneAppConfig),
            ztPreferencesStoreProvider.overrideWithValue(
              InMemoryPreferencesStore(),
            ),
            telecomProvider.overrideWith((ref) => Telecom(telecom)),
            phoneDataProvider.overrideWith((ref) => data = FakePhoneData(ref)),
            contactSettingsProvider.overrideWith(
              (ref) => Stream<List<ContactCallSettings>>.value(
                <ContactCallSettings>[?settings],
              ),
            ),
            phoneAccountsProvider.overrideWith(
              (ref) async => const <PhoneAccount>[],
            ),
            phoneEventsProvider.overrideWith(
              (ref) => Stream<List<SuiteEvent>>.value(const <SuiteEvent>[]),
            ),
          ],
          child: MaterialApp(
            locale: locale,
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

    /// A button that opens Dana's sheet, as a tap on her in Contacts does.
    Widget sheetOpener() => Scaffold(
      body: Consumer(
        builder: (BuildContext context, WidgetRef ref, Widget? _) => TextButton(
          onPressed: () => showNumberSheet(
            context,
            ref,
            number: dana.callNumber(
              ref.read(contactSettingsByIdProvider)['dana']?.defaultPhone,
            )!,
            contact: dana,
          ),
          child: const Text('open'),
        ),
      ),
    );

    testWidgets('the sheet puts the defaults first and lists the emails', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        sheetOpener(),
        settings: const ContactCallSettings(
          contactId: 'dana',
          defaultPhone: '03-555-0100',
          defaultEmail: 'dana.cohen@work.example',
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final Finder numbers = find.byWidgetPredicate(
        (Widget w) =>
            w is ListTile &&
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('number-'),
      );
      expect(
        tester
            .widgetList<ListTile>(numbers)
            .map((ListTile t) => (t.key! as ValueKey<String>).value),
        <String>[
          'number-03-555-0100',
          'number-+972541234567',
          'number-08-600-0200',
        ],
      );
      expect(find.text('Call (default)'), findsOneWidget);
      expect(find.text('Send an email (default)'), findsOneWidget);
      expect(find.text('Send an email'), findsOneWidget);
      final double defaultEmail = tester
          .getTopLeft(
            find.byKey(const ValueKey<String>('email-Dana.Cohen@Work.example')),
          )
          .dy;
      final double otherEmail = tester
          .getTopLeft(
            find.byKey(const ValueKey<String>('email-dana@home.example')),
          )
          .dy;
      expect(defaultEmail, lessThan(otherEmail));
      expect(
        find.text(
          'Touch and hold a number or address to make it the one a tap uses.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('tapping an address opens a new email to it', (
      WidgetTester tester,
    ) async {
      await pump(tester, sheetOpener());
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('email-Dana.Cohen@Work.example')),
      );
      await tester.pumpAndSettle();
      expect(launched.single.method, 'launch');
      expect(
        (launched.single.arguments as Map<Object?, Object?>)['url'],
        'mailto:Dana.Cohen@Work.example',
      );
    });

    testWidgets('touching and holding a number makes it the default', (
      WidgetTester tester,
    ) async {
      await pump(tester, sheetOpener());
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.longPress(
        find.byKey(const ValueKey<String>('number-08-600-0200')),
      );
      await tester.pumpAndSettle();
      expect(data.saved.single.contactId, 'dana');
      expect(data.saved.single.defaultPhone, '08-600-0200');
      expect(data.saved.single.defaultEmail, isNull);
      expect(find.textContaining('default number is now'), findsOneWidget);
    });

    testWidgets('a contact with one number and no email gets no defaults', (
      WidgetTester tester,
    ) async {
      const PhoneContact bob = PhoneContact(
        id: 'bob',
        name: 'Bob',
        phones: <String>['07700 900456'],
      );
      await pump(
        tester,
        Scaffold(
          body: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) =>
                TextButton(
                  onPressed: () => showNumberSheet(
                    context,
                    ref,
                    number: bob.phones.first,
                    contact: bob,
                  ),
                  child: const Text('open'),
                ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Call'), findsOneWidget);
      expect(find.text('Call (default)'), findsNothing);
      expect(find.byIcon(Icons.email_outlined), findsNothing);
      expect(find.textContaining('Touch and hold'), findsNothing);
    });

    testWidgets('the settings page picks the default number and email', (
      WidgetTester tester,
    ) async {
      await pump(tester, const ContactCallSettingsPage(contact: dana));
      expect(find.text('Default number'), findsOneWidget);
      expect(find.text('Default email'), findsOneWidget);
      // Above the ringtone.
      expect(
        tester.getTopLeft(find.text('Default number')).dy,
        lessThan(tester.getTopLeft(find.text('Ringtone')).dy),
      );

      await tester.tap(find.text('Default number'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ltr('08-600-0200')).last);
      await tester.pumpAndSettle();
      expect(data.saved.last.defaultPhone, '08-600-0200');

      await tester.tap(find.text('Default email'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ltr('Dana.Cohen@Work.example')).last);
      await tester.pumpAndSettle();
      expect(data.saved.last.defaultEmail, 'Dana.Cohen@Work.example');
    });

    testWidgets('a contact with one number has no default rows', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        const ContactCallSettingsPage(
          contact: PhoneContact(
            id: 'bob',
            name: 'Bob',
            phones: <String>['07700 900456'],
            emails: <String>['bob@example.com'],
          ),
        ),
      );
      expect(find.text('Default number'), findsNothing);
      expect(find.text('Default email'), findsNothing);
    });

    testWidgets('Hebrew: the rows are translated', (WidgetTester tester) async {
      await pump(
        tester,
        const ContactCallSettingsPage(contact: dana),
        locale: ZtLanguages.hebrew,
      );
      expect(find.text('מספר ברירת מחדל'), findsOneWidget);
      expect(find.text('אימייל ברירת מחדל'), findsOneWidget);
    });
  });
}
