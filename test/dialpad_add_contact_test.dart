import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_phone/contacts/phone_contact.dart';
import 'package:zerotrust_phone/contacts/vault_contacts.dart';
import 'package:zerotrust_phone/l10n/l10n.dart';
import 'package:zerotrust_phone/pages/dialpad_page.dart';
import 'package:zerotrust_phone/telecom/telecom.dart';

class _Telecom extends Telecom {
  final List<String> added = <String>[];

  @override
  Future<void> addContact(String number) async => added.add(number);
}

/// The plus beside a typed number that isn't saved yet: one tap opens
/// "add contact" with the number filled in.
void main() {
  late _Telecom telecom;

  setUp(() => telecom = _Telecom());

  Future<void> pump(
    WidgetTester tester, {
    Locale locale = ZtLanguages.english,
    String number = '',
    List<PhoneContact> contacts = const <PhoneContact>[],
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          telecomProvider.overrideWithValue(telecom),
          phoneContactsProvider.overrideWith(
            (ref) => Stream<List<PhoneContact>>.value(contacts),
          ),
          callLogProvider.overrideWith((ref) async => const <CallLogEntry>[]),
          homeCountryProvider.overrideWith((ref) async => 'IL'),
        ],
        child: MaterialApp(
          locale: locale,
          supportedLocales: ZtLanguages.supported,
          localizationsDelegates: const <LocalizationsDelegate<Object>>[
            AppL10n.delegate,
            ...ZtLanguages.delegates,
          ],
          home: DialpadPage(initialNumber: number),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final Finder plus = find.byKey(const ValueKey<String>('dial-add-contact'));

  testWidgets('no plus until a number is typed', (WidgetTester tester) async {
    await pump(tester);
    expect(plus, findsNothing);
  });

  testWidgets('typing a number shows the plus left of it, and a tap adds '
      'that number', (WidgetTester tester) async {
    await pump(tester);
    for (final String d in '0541234567'.split('')) {
      await tester.tap(find.text(d).last);
    }
    await tester.pumpAndSettle();

    expect(plus, findsOneWidget);
    expect(find.byTooltip('Add to contacts'), findsOneWidget);
    // On the number's row, left of the field, above the keypad.
    final Rect field = tester.getRect(find.byType(TextField));
    final Rect button = tester.getRect(plus);
    expect(button.center.dy, closeTo(field.center.dy, 4));
    expect(button.right, lessThanOrEqualTo(field.left + 1));

    await tester.tap(plus);
    await tester.pumpAndSettle();
    expect(telecom.added, <String>['0541234567']);
  });

  testWidgets('the number stays where it is when the plus appears', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    final Rect before = tester.getRect(find.byType(TextField));
    await tester.tap(find.text('5'));
    await tester.pumpAndSettle();
    expect(plus, findsOneWidget);
    expect(tester.getRect(find.byType(TextField)), before);
  });

  testWidgets('a saved number shows no plus', (WidgetTester tester) async {
    await pump(
      tester,
      number: '054-123-4567',
      contacts: const <PhoneContact>[
        PhoneContact(id: 'c1', name: 'Dana', phones: <String>['+972541234567']),
      ],
    );
    expect(plus, findsNothing);
  });

  testWidgets('pauses and waits are left out of the saved number', (
    WidgetTester tester,
  ) async {
    await pump(tester, number: '031234567,;5');
    await tester.tap(plus);
    await tester.pumpAndSettle();
    expect(telecom.added, <String>['031234567']);
  });

  testWidgets('codes like *#06# show no plus', (WidgetTester tester) async {
    await pump(tester, number: '*#06#');
    expect(plus, findsNothing);
  });

  testWidgets('the plus says "add to contacts" in Hebrew too', (
    WidgetTester tester,
  ) async {
    await pump(tester, locale: ZtLanguages.hebrew, number: '0541234567');
    expect(find.byTooltip('הוספה לאנשי הקשר'), findsOneWidget);
  });
}
