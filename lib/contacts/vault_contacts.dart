import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zt_suite_items/zt_suite_items.dart';
import 'package:zerotrust_phone/app/sibling_keys.dart';
import 'package:zerotrust_phone/contacts/phone_contact.dart';
import 'package:zerotrust_phone/data/mirror_items.dart';

/// The ZT Contacts app id, whose items hold the address book.
const String contactsAppId = 'contacts';

/// Phone's own encrypted copy of the address book (`phone_contacts`),
/// opened with the Contacts key and kept up to date from the account's
/// Contacts items. Read only; separate from ZT Contacts' own file, so
/// deleting it loses nothing.
final contactsMirrorProvider = FutureProvider<ZtSiblingMirror>(
  (ref) => openSiblingMirror(
    ref,
    reader: 'phone',
    appId: contactsAppId,
    key: ref.watch(
      siblingKeysProvider.select(
        (Map<String, Uint8List> keys) => keys[contactsAppId],
      ),
    ),
  ),
);

/// [contacts] sorted by name, capitals aside.
List<PhoneContact> contactsByName(List<PhoneContact> contacts) {
  // Each name is lowered once, not once per comparison.
  final List<(String, PhoneContact)> keyed =
      <(String, PhoneContact)>[
        for (final PhoneContact c in contacts) (c.name.toLowerCase(), c),
      ]..sort(
        ((String, PhoneContact) a, (String, PhoneContact) b) =>
            a.$1.compareTo(b.$1),
      );
  return <PhoneContact>[for (final (String, PhoneContact) k in keyed) k.$2];
}

/// The address book in [mirror] now, then after every change, sorted by
/// name. Only the contacts that changed are read again (see [MirrorItems]):
/// the store announces every write, pulls included.
Stream<List<PhoneContact>> watchContacts(ZtSiblingMirror mirror) =>
    MirrorItems<PhoneContact>.of(
      mirror.store,
      refreshed: const Stream<void>.empty(),
      parse: PhoneContact.fromItem,
    ).watch().map(contactsByName);

/// The address book, sorted by name. Empty while locked, before the
/// first pull, or without an account.
final phoneContactsProvider = StreamProvider<List<PhoneContact>>((ref) async* {
  // Without an account there is no ZT Contacts address book to read.
  if (ref.watch(ztLocalVaultOpenProvider)) {
    yield const <PhoneContact>[];
    return;
  }
  final ZtSiblingMirror mirror = await ref.watch(contactsMirrorProvider.future);
  yield* watchContacts(mirror);
});

final contactDirectoryProvider = Provider<ContactDirectory>((ref) {
  final List<PhoneContact>? contacts = ref.watch(phoneContactsProvider).value;
  return contacts == null ? ContactDirectory.empty : ContactDirectory(contacts);
});

/// The contact [id] from [lists], the address book as it changes: at once
/// when it's already there, otherwise as soon as a later list has it (a
/// contact just made in ZT Contacts arrives with the next pull). Null
/// when it hasn't come within [wait].
Future<PhoneContact?> awaitContact(
  Stream<List<PhoneContact>> lists,
  String id, {
  Duration wait = const Duration(seconds: 20),
}) async {
  final Completer<PhoneContact?> found = Completer<PhoneContact?>();
  void finish(PhoneContact? contact) {
    if (!found.isCompleted) found.complete(contact);
  }

  final StreamSubscription<List<PhoneContact>> subscription = lists.listen(
    (List<PhoneContact> list) {
      for (final PhoneContact c in list) {
        if (c.id == id) return finish(c);
      }
    },
    // The stream ended, or the vault locked.
    onError: (Object _) => finish(null),
    onDone: () => finish(null),
    cancelOnError: true,
  );
  final Timer timer = Timer(wait, () => finish(null));
  try {
    return await found.future;
  } finally {
    // Always stop listening: a wait that ran out must not leave the
    // address book watched.
    timer.cancel();
    unawaited(subscription.cancel());
  }
}
