import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zt_suite_items/zt_suite_items.dart';
import 'package:zerotrust_phone/calendar/phone_calendar.dart';
import 'package:zerotrust_phone/contacts/vault_contacts.dart';
import 'package:zerotrust_phone/services/notes_bridge.dart';
import 'package:zerotrust_phone/services/tasks_bridge.dart';

/// The keys of the ZT apps Phone reads or adds to, by app id: Contacts
/// (names), Calendar (meetings, read only), Tasks (call back tasks) and
/// Notes (call notes and transcripts). Derived from the account key at
/// unlock (see AppGate) and zeroed when the vault locks. Without an
/// account there are none.
final siblingKeysProvider =
    NotifierProvider<ZtSiblingKeys, Map<String, Uint8List>>(
      () => ZtSiblingKeys(<String>{
        contactsAppId,
        calendarAppId,
        tasksAppId,
        notesAppId,
      }),
    );

/// The file name of Phone's own copy of [appId]'s items, such as
/// `phone_contacts`. Never changes, or the copy on a phone is pulled again.
String phoneMirrorName(String appId) =>
    ZtSiblingMirror.nameFor(reader: 'phone', appId: appId);
