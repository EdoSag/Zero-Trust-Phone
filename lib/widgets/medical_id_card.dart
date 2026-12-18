import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:zerotrust_phone/l10n/l10n.dart';
import 'package:zerotrust_phone/services/medical_id.dart';

/// A day in the app's language ("4 May 1990").
String medicalIdDate(BuildContext context, DateTime day) => DateFormat.yMMMd(
  Localizations.localeOf(context).toLanguageTag(),
).format(day);

/// A Medical ID laid out for a quick read: who, allergies first (in the
/// warning colour, "None recorded" when empty), then conditions, current
/// medicines, blood type, other information and who to call. With
/// [onCall], every emergency contact gets a call button.
class MedicalIdCardView extends StatelessWidget {
  const MedicalIdCardView({super.key, required this.card, this.onCall});

  final MedicalIdCard card;
  final void Function(EmergencyContact contact)? onCall;

  @override
  Widget build(BuildContext context) {
    final AppL10n l = context.l10n;
    final ThemeData theme = Theme.of(context);
    final Color danger = theme.colorScheme.error;

    Widget section(
      IconData icon,
      String title,
      List<Widget> body, {
      Color? color,
    }) => Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(color: color),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ...body,
        ],
      ),
    );
    List<Widget> lines(List<String> items) => <Widget>[
      for (final String s in items) Text(s, style: theme.textTheme.bodyLarge),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (card.person.isNotEmpty || card.born != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (card.person.isNotEmpty)
                  Text(card.person, style: theme.textTheme.headlineSmall),
                if (card.born != null)
                  Text(
                    l.medicalIdBorn(medicalIdDate(context, card.born!)),
                    style: theme.textTheme.bodyMedium,
                  ),
              ],
            ),
          ),
        section(
          Icons.warning_amber_rounded,
          l.medicalIdAllergies,
          card.allergies.isEmpty
              ? <Widget>[
                  Text(
                    l.medicalIdNoneRecorded,
                    style: theme.textTheme.bodyMedium,
                  ),
                ]
              : lines(card.allergies),
          color: danger,
        ),
        if (card.conditions.isNotEmpty)
          section(
            Icons.monitor_heart_outlined,
            l.medicalIdConditions,
            lines(card.conditions),
          ),
        if (card.medicines.isNotEmpty)
          section(
            Icons.medication_outlined,
            l.medicalIdMedicines,
            lines(card.medicines),
          ),
        if (card.bloodType.isNotEmpty)
          section(Icons.bloodtype_outlined, l.medicalIdBloodType, <Widget>[
            Text(ltr(card.bloodType), style: theme.textTheme.bodyLarge),
          ]),
        if (card.notes.isNotEmpty)
          section(Icons.info_outline, l.medicalIdNotes, <Widget>[
            Text(card.notes, style: theme.textTheme.bodyLarge),
          ]),
        if (card.contacts.isNotEmpty) ...<Widget>[
          section(
            Icons.contact_phone_outlined,
            l.medicalIdContacts,
            const <Widget>[],
          ),
          for (final EmergencyContact c in card.contacts)
            ListTile(
              key: ValueKey<String>('medical-contact-${c.phone}'),
              contentPadding: const EdgeInsetsDirectional.only(
                start: 16,
                end: 8,
              ),
              title: Text(c.name.isEmpty ? ltr(c.phone) : c.name),
              subtitle: c.name.isEmpty ? null : Text(ltr(c.phone)),
              trailing: onCall == null
                  ? null
                  : IconButton.filledTonal(
                      tooltip: l.medicalIdCall(
                        c.name.isEmpty ? ltr(c.phone) : c.name,
                      ),
                      icon: const Icon(Icons.call),
                      onPressed: () => onCall!(c),
                    ),
              onTap: onCall == null ? null : () => onCall!(c),
            ),
        ],
      ],
    );
  }
}
