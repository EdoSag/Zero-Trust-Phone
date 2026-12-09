import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_phone/telecom/telecom.dart';

/// Someone to call in an emergency.
class EmergencyContact {
  const EmergencyContact({required this.name, required this.phone});
  final String name;
  final String phone;
}

/// One person's Medical ID as ZT Meds hands it over (its "Share with ZT
/// Phone" screen): what a paramedic should know at once. Version 1 of
/// the card; keys this version doesn't know are ignored.
class MedicalIdCard {
  const MedicalIdCard({
    this.person = '',
    this.born,
    this.bloodType = '',
    this.allergies = const <String>[],
    this.conditions = const <String>[],
    this.medicines = const <String>[],
    this.notes = '',
    this.contacts = const <EmergencyContact>[],
    this.at,
  });

  /// The card in [raw], or null when it isn't one.
  static MedicalIdCard? parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final Object? j = jsonDecode(raw);
      if (j is! Map<String, Object?>) return null;
      String text(Object? v) => v is String ? v.trim() : '';
      List<String> lines(Object? v) => <String>[
        if (v is List)
          for (final Object? s in v)
            if (s is String && s.trim().isNotEmpty) s.trim(),
      ];
      final String born = text(j['born']);
      return MedicalIdCard(
        person: text(j['person']),
        born: born.isEmpty ? null : DateTime.tryParse(born),
        bloodType: text(j['bloodType']),
        allergies: lines(j['allergies']),
        conditions: lines(j['conditions']),
        medicines: lines(j['medicines']),
        notes: text(j['notes']),
        contacts: <EmergencyContact>[
          if (j['contacts'] is List)
            for (final Object? c in j['contacts']! as List<Object?>)
              if (c is Map && text(c['phone']).isNotEmpty)
                EmergencyContact(
                  name: text(c['name']),
                  phone: text(c['phone']),
                ),
        ],
        at: DateTime.tryParse(text(j['at'])),
      );
    } on Object {
      return null;
    }
  }

  final String person;
  final DateTime? born;
  final String bloodType;
  final List<String> allergies;
  final List<String> conditions;

  /// The medicines taken these days, one line each, as ZT Meds wrote them.
  final List<String> medicines;
  final String notes;
  final List<EmergencyContact> contacts;

  /// When ZT Meds handed the card over.
  final DateTime? at;
}

/// The Medical ID kept on this phone and whether the lock screen shows it.
class MedicalIdState {
  const MedicalIdState({this.card, this.lockScreen = true});
  final MedicalIdCard? card;

  /// The lock screen notice is wanted (shown only while there's a card).
  final bool lockScreen;
}

/// The Medical ID from ZT Meds (P-3). Kept in the phone's secure
/// preferences, not the vault: the lock screen card must open while ZT
/// Phone, and the phone itself, are locked.
class MedicalId extends AsyncNotifier<MedicalIdState> {
  static const String cardKey = 'medical_id';
  static const String lockScreenKey = 'medical_id_lock_screen';

  @override
  Future<MedicalIdState> build() async {
    final PreferencesStore prefs = ref.read(ztPreferencesStoreProvider);
    return MedicalIdState(
      card: MedicalIdCard.parse(await prefs.read(cardKey)),
      lockScreen: await prefs.read(lockScreenKey) != '0',
    );
  }

  /// Asks ZT Meds for a card (the user picks whose there) and keeps it.
  /// False when the user went back or the answer isn't a card.
  Future<bool> fetch() async {
    final String? raw = await ref.read(telecomProvider).requestMedicalId();
    final MedicalIdCard? card = MedicalIdCard.parse(raw);
    if (card == null) return false;
    final bool lockScreen = (await future).lockScreen;
    await ref.read(ztPreferencesStoreProvider).write(cardKey, raw!);
    state = AsyncData<MedicalIdState>(
      MedicalIdState(card: card, lockScreen: lockScreen),
    );
    await ref.read(telecomProvider).setMedicalIdNotice(lockScreen);
    return true;
  }

  Future<void> setLockScreen(bool on) async {
    final MedicalIdState now = await future;
    await ref
        .read(ztPreferencesStoreProvider)
        .write(lockScreenKey, on ? '1' : '0');
    state = AsyncData<MedicalIdState>(
      MedicalIdState(card: now.card, lockScreen: on),
    );
    await ref.read(telecomProvider).setMedicalIdNotice(on && now.card != null);
  }

  /// Takes the card off this phone, and its notice off the lock screen.
  Future<void> remove() async {
    final MedicalIdState now = await future;
    await ref.read(ztPreferencesStoreProvider).write(cardKey, '');
    state = AsyncData<MedicalIdState>(
      MedicalIdState(lockScreen: now.lockScreen),
    );
    await ref.read(telecomProvider).setMedicalIdNotice(false);
  }
}

final medicalIdProvider = AsyncNotifierProvider<MedicalId, MedicalIdState>(
  MedicalId.new,
);
