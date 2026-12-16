import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zt_suite_items/zt_suite_items.dart';
import 'package:zerotrust_phone/app/sibling_keys.dart';
import 'package:zerotrust_phone/contacts/phone_contact.dart';
import 'package:zerotrust_phone/data/mirror_items.dart';

/// The ZT Calendar app id, whose items hold the events (P26).
const String calendarAppId = 'calendar';

/// One occurrence of an event, repeating ones expanded.
@immutable
class Meeting {
  const Meeting({required this.event, required this.start, required this.end});

  final SuiteEvent event;
  final DateTime start;
  final DateTime end;

  String get title => event.title;
  bool get allDay => event.allDay;
}

abstract final class Meetings {
  /// Every occurrence that overlaps `[from, to)`, by start time, from the
  /// suite's reader ([SuiteEvents.between]): changed occurrences replace
  /// the series' own, and a repeating event made in another time zone
  /// keeps that zone's wall clock, as ZT Calendar shows it.
  static List<Meeting> between(
    List<SuiteEvent> events,
    DateTime from,
    DateTime to,
  ) => <Meeting>[
    for (final SuiteOccurrence o in SuiteEvents.between(
      events,
      from,
      to,
      limit: 200,
    ))
      Meeting(event: o.event, start: o.start, end: o.end),
  ];

  /// Whether [m] is with [contact]: the contact is linked to the event in
  /// ZT Calendar, or the title names them in full ("Lunch with Dana Levi").
  static bool isWith(Meeting m, PhoneContact contact) {
    if (m.event.contactIds.contains(contact.id)) return true;
    final String name = contact.name.trim().toLowerCase();
    if (name.split(RegExp(r'\s+')).length < 2) return false;
    return m.title.toLowerCase().contains(name);
  }

  /// How far ahead Phone looks for meetings.
  static const Duration week = Duration(days: 7);

  /// The next meeting with [contact] that hasn't ended, within [ahead].
  ///
  /// For one contact. For the whole address book expand the calendar once
  /// with [between] and ask a [MeetingFinder]: expanding it again for every
  /// contact froze the app with a full calendar and a long contact list.
  static Meeting? nextWith(
    List<SuiteEvent> events,
    PhoneContact contact,
    DateTime now, {
    Duration ahead = week,
  }) => MeetingFinder(between(events, now, now.add(ahead))).nextWith(contact);

  /// Times I'm in a timed meeting in `[now, now + ahead)`, overlapping
  /// ones joined. All-day events (holidays, trips) don't count.
  static List<(DateTime, DateTime)> busy(
    List<SuiteEvent> events,
    DateTime now, {
    Duration ahead = week,
  }) => busyIn(between(events, now, now.add(ahead)));

  /// [busy] for meetings already expanded with [between].
  static List<(DateTime, DateTime)> busyIn(List<Meeting> meetings) {
    final List<(DateTime, DateTime)> out = <(DateTime, DateTime)>[];
    for (final Meeting m in meetings) {
      if (m.allDay || !m.end.isAfter(m.start)) continue;
      if (out.isNotEmpty && !m.start.isAfter(out.last.$2)) {
        final (DateTime s, DateTime e) = out.removeLast();
        out.add((s, m.end.isAfter(e) ? m.end : e));
      } else {
        out.add((m.start, m.end));
      }
    }
    return out;
  }
}

/// Finds each contact's next meeting among meetings already expanded with
/// [Meetings.between] (sorted by start), without expanding the calendar
/// again per contact. Answers the same as [Meetings.isWith] would.
class MeetingFinder {
  MeetingFinder(this.meetings)
    : _titles = <String>[
        for (final Meeting m in meetings) m.title.toLowerCase(),
      ] {
    for (int i = 0; i < meetings.length; i++) {
      for (final String id in meetings[i].event.contactIds) {
        _linked.putIfAbsent(id, () => i);
      }
    }
  }

  final List<Meeting> meetings;
  final List<String> _titles;

  /// Contact id to the first meeting it is linked to in ZT Calendar.
  final Map<String, int> _linked = <String, int>{};

  static final RegExp _space = RegExp(r'\s');

  /// The first meeting with [contact], or null.
  Meeting? nextWith(PhoneContact contact) {
    if (meetings.isEmpty) return null;
    int? first = _linked[contact.id];
    // A title only counts when it names the contact in full: "Lunch with
    // Dana Levi", not every "Dana".
    final String name = contact.name.trim().toLowerCase();
    if (_space.hasMatch(name)) {
      final int end = first ?? meetings.length;
      for (int i = 0; i < end; i++) {
        if (_titles[i].contains(name)) {
          first = i;
          break;
        }
      }
    }
    return first == null ? null : meetings[first];
  }
}

/// Phone's own encrypted copy of the calendar (`phone_calendar`), opened
/// with the Calendar key and kept up to date from the account's Calendar
/// items. Read only; deleting it loses nothing.
final calendarMirrorProvider = FutureProvider<ZtSiblingMirror>(
  (ref) => openSiblingMirror(
    ref,
    reader: 'phone',
    appId: calendarAppId,
    key: ref.watch(
      siblingKeysProvider.select(
        (Map<String, Uint8List> keys) => keys[calendarAppId],
      ),
    ),
  ),
);

/// The calendar's events (series unexpanded). Empty while locked, before
/// the first pull, when ZT Calendar isn't used, or without an account.
final phoneEventsProvider = StreamProvider<List<SuiteEvent>>((ref) async* {
  // Without an account there is no ZT Calendar to read.
  if (ref.watch(ztLocalVaultOpenProvider)) {
    yield const <SuiteEvent>[];
    return;
  }
  final ZtSiblingMirror mirror = await ref.watch(calendarMirrorProvider.future);
  // Only the events that changed are read again (see [MirrorItems]).
  yield* MirrorItems<SuiteEvent>.of(
    mirror.store,
    refreshed: const Stream<void>.empty(),
    parse: SuiteEvent.fromItem,
  ).watch();
});
