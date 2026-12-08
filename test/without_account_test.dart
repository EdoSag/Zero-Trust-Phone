import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_phone/calendar/phone_calendar.dart';
import 'package:zerotrust_phone/contacts/phone_contact.dart';
import 'package:zerotrust_phone/contacts/vault_contacts.dart';
import 'package:zerotrust_phone/l10n/l10n.dart';
import 'package:zerotrust_phone/pages/contacts_page.dart';

/// Used without an account, Phone has no ZT Contacts address book or ZT
/// Calendar to read: both are empty, nothing waits for a key that never
/// comes, and the Contacts tab says the address book needs an account.
void main() {
  test('the address book and calendar are empty, not stuck', () async {
    final ProviderContainer container = ProviderContainer(
      overrides: [ztLocalVaultOpenProvider.overrideWithValue(true)],
    );
    addTearDown(container.dispose);
    // Kept alive while read, as a screen would.
    container.listen(phoneContactsProvider, (_, _) {});
    container.listen(phoneEventsProvider, (_, _) {});
    expect(await container.read(phoneContactsProvider.future), isEmpty);
    expect(await container.read(phoneEventsProvider.future), isEmpty);
  });

  for (final bool local in <bool>[true, false]) {
    testWidgets('the Contacts tab says it needs an account: $local', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ztLocalVaultOpenProvider.overrideWithValue(local),
            phoneContactsProvider.overrideWith(
              (ref) => Stream<List<PhoneContact>>.value(const <PhoneContact>[]),
            ),
          ],
          child: MaterialApp(
            theme: ZtTheme.dark(accent: const Color(0xFF22C55E)),
            supportedLocales: ZtLanguages.supported,
            localizationsDelegates: const <LocalizationsDelegate<Object>>[
              AppL10n.delegate,
              ...ZtLanguages.delegates,
            ],
            home: const Scaffold(body: ContactsPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('contacts-need-account')),
        local ? findsOneWidget : findsNothing,
      );
    });
  }
}
