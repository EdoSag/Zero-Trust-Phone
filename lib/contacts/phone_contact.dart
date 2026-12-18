import 'package:zt_suite_items/zt_suite_items.dart';
import 'package:zerotrust_phone/util/phone_numbers.dart';

/// What the dialer needs of a ZT Contacts contact. Read from the encrypted
/// Contacts items; Phone never writes them.
class PhoneContact {
  const PhoneContact({
    required this.id,
    required this.name,
    required this.phones,
    this.emails = const <String>[],
    this.company = '',
    this.isFavorite = false,
    this.isBlocked = false,
  });

  final String id;
  final String name;
  final List<String> phones;

  /// Their email addresses, in ZT Contacts' order.
  final List<String> emails;
  final String company;
  final bool isFavorite;
  final bool isBlocked;

  /// A contact item's JSON (Contacts `VaultContact.toJson`), or null when it
  /// isn't a live contact. Read with the suite's contact reader
  /// ([SuiteContact]), which tolerates fields newer Contacts versions add.
  ///
  /// One rule stays Phone's own: a contact with no name or company is
  /// named by its first phone number, never by an email address, and one
  /// with neither name nor number isn't listed.
  static PhoneContact? fromItem(String id, Map<String, Object?>? json) {
    final SuiteContact? c = SuiteContact.fromItem(id, json);
    if (c == null || json == null) return null;
    String name = c.name;
    if (!_named(json)) {
      if (c.phones.isEmpty) return null;
      name = c.phones.first;
    }
    return PhoneContact(
      id: c.id,
      name: name,
      phones: c.phones,
      emails: c.emails,
      company: c.company,
      isFavorite: c.isFavorite,
      isBlocked: c.isBlocked,
    );
  }

  /// Whether the contact has a name or a company to show.
  static bool _named(Map<String, Object?> json) {
    String str(Object? v) => v is String ? v.trim() : '';
    return str(json['displayName']).isNotEmpty ||
        str(json['firstName']).isNotEmpty ||
        str(json['lastName']).isNotEmpty ||
        str(json['company']).isNotEmpty;
  }

  /// The number a tap calls: [preferred] (the default number chosen in
  /// ZT Phone) while it's still one of theirs, else their first number.
  /// Null when they have no number.
  String? callNumber(String? preferred) {
    final int i = _defaultIndex(phones, preferred, PhoneNumbers.same);
    return i < 0 ? null : phones[i];
  }

  /// The address "Send an email" writes to, chosen like [callNumber].
  String? emailAddress(String? preferred) {
    final int i = _defaultIndex(emails, preferred, sameEmail);
    return i < 0 ? null : emails[i];
  }

  /// Their numbers with the one a tap calls first, the rest in order.
  List<String> phonesDefaultFirst(String? preferred) =>
      _moveFirst(phones, _defaultIndex(phones, preferred, PhoneNumbers.same));

  /// Their addresses with the default one first, the rest in order.
  List<String> emailsDefaultFirst(String? preferred) =>
      _moveFirst(emails, _defaultIndex(emails, preferred, sameEmail));

  /// Whether two spellings are one address: case and spaces don't count.
  static bool sameEmail(String a, String b) {
    final String x = a.trim().toLowerCase();
    return x.isNotEmpty && x == b.trim().toLowerCase();
  }

  /// Where [preferred] is in [values], or 0 (the first) when it isn't
  /// there; -1 when [values] is empty.
  static int _defaultIndex(
    List<String> values,
    String? preferred,
    bool Function(String, String) same,
  ) {
    if (values.isEmpty) return -1;
    if (preferred != null) {
      // The one saved, as written, before another spelling of it: two
      // numbers can differ only in what's dialled after them (P15).
      final int exact = values.indexOf(preferred);
      if (exact >= 0) return exact;
      for (int i = 0; i < values.length; i++) {
        if (same(values[i], preferred)) return i;
      }
    }
    return 0;
  }

  static List<String> _moveFirst(List<String> values, int i) => i <= 0
      ? values
      : <String>[values[i], ...values.sublist(0, i), ...values.sublist(i + 1)];

  bool matches(String query) {
    final String q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (name.toLowerCase().contains(q) || company.toLowerCase().contains(q)) {
      return true;
    }
    final String digits = q.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.length >= 3 &&
        phones.any((String p) => PhoneNumbers.normalize(p).contains(digits));
  }
}

/// Names by number, for calls and the call history.
class ContactDirectory {
  ContactDirectory(this.contacts) {
    for (final PhoneContact c in contacts) {
      for (final String p in c.phones) {
        final String key = PhoneNumbers.lookupKey(p);
        if (key.isNotEmpty) _byKey.putIfAbsent(key, () => c);
      }
    }
  }

  static final ContactDirectory empty = ContactDirectory(const []);

  final List<PhoneContact> contacts;
  final Map<String, PhoneContact> _byKey = <String, PhoneContact>{};

  PhoneContact? lookup(String number) => _byKey[PhoneNumbers.lookupKey(number)];

  /// Lookup key to name, handed to the in-call screen while unlocked.
  Map<String, String> get namesByKey => <String, String>{
    for (final MapEntry<String, PhoneContact> e in _byKey.entries)
      e.key: e.value.name,
  };
}
