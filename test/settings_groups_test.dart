import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_phone/contacts/phone_contact.dart';
import 'package:zerotrust_phone/contacts/vault_contacts.dart';
import 'package:zerotrust_phone/data/phone_items.dart';
import 'package:zerotrust_phone/l10n/l10n.dart';
import 'package:zerotrust_phone/pages/blocked_numbers_page.dart';
import 'package:zerotrust_phone/pages/settings_page.dart';
import 'package:zerotrust_phone/telecom/telecom.dart';

class _Telecom extends Telecom {
  bool isDefault = true;

  @override
  Future<bool> isDefaultDialer() async => isDefault;

  @override
  Future<int> deleteCallsBefore(DateTime cutoff) async => 0;
}

/// Every group of Phone's settings on one scrolling page, the way the
/// shared settings screen draws a group: its name, then its rows.
class _AllGroups extends ConsumerWidget {
  const _AllGroups(this.onGroups);

  final void Function(List<ZtSettingsGroup>) onGroups;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<ZtSettingsGroup> groups = const PhoneSettingsPage().groups(
      context,
      ref,
    );
    onGroups(groups);
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: <Widget>[
            for (final ZtSettingsGroup g in groups) ...<Widget>[
              ListTile(
                key: ValueKey<String>('group-${g.id}'),
                leading: Icon(g.icon),
                title: Text(g.title),
                subtitle: Text(g.summary ?? ''),
              ),
              for (final ZtSettingsRow r in g.rows)
                if (!r.isElsewhere) r.child!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Phone's settings sorted into groups for the shared settings screen:
/// nothing lost in the move, every row found by search, in English and
/// Hebrew, drawn with the app's look.
void main() {
  late List<ZtSettingsGroup> groups;
  late _Telecom telecom;
  late CallProtection protection;

  setUp(() {
    telecom = _Telecom();
    protection = const CallProtection();
  });

  Future<void> pump(
    WidgetTester tester, {
    String locale = 'en',
    Size screen = const Size(412, 915),
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = screen;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        retry: (int count, Object error) => null,
        overrides: [
          ztPreferencesStoreProvider.overrideWithValue(
            InMemoryPreferencesStore(),
          ),
          telecomProvider.overrideWithValue(telecom),
          callProtectionProvider.overrideWithValue(protection),
          phoneContactsProvider.overrideWith(
            (ref) => Stream<List<PhoneContact>>.value(const <PhoneContact>[]),
          ),
        ],
        child: MaterialApp(
          theme: ZtTheme.dark(accent: const Color(0xFF22C55E)),
          locale: Locale(locale),
          supportedLocales: ZtLanguages.supported,
          localizationsDelegates: const <LocalizationsDelegate<Object>>[
            AppL10n.delegate,
            ...ZtLanguages.delegates,
          ],
          home: _AllGroups((List<ZtSettingsGroup> g) => groups = g),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<String> titles(String id) => <String>[
    for (final ZtSettingsRow r in groups.firstWhere((g) => g.id == id).rows)
      if (!r.isElsewhere) r.title!,
  ];

  List<String> found(String query) => <String>[
    for (final (ZtSettingsGroup g, int i) in ztSearchSettings(groups, query))
      '${g.id}: ${g.rows[i].title}',
  ];

  String summary(String id) => groups.firstWhere((g) => g.id == id).summary!;

  testWidgets('four groups, in order, and no setting lost in the move', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    expect(
      <String>[for (final ZtSettingsGroup g in groups) g.title],
      <String>[
        'Calls',
        'Blocking and protection',
        'History and recordings',
        'Contacts and calendar',
      ],
    );
    expect(titles('calls'), <String>[
      'Default Phone app',
      'Keypad and handling',
      'Quick replies',
      'SIM for each number',
      'Accessibility and video',
      'Voicemail',
      'My card',
      'Medical ID',
    ]);
    expect(titles('protection'), <String>[
      'Call protection',
      'Do Not Disturb and starred contacts',
    ]);
    expect(titles('history'), <String>[
      'Keep call history',
      'Call history backup',
      'Recordings and voicemail',
      'Show details on the home screen',
    ]);
    expect(titles('connected'), <String>[
      'Names from ZT Contacts',
      'Calendar and calls',
    ]);
    // The keys other screens and tests look for moved with their rows.
    expect(find.byKey(const ValueKey<String>('recordings-row')), findsOne);
    expect(
      find.byKey(const ValueKey<String>('recents-widget-details')),
      findsOne,
    );
    // The two lists live in the home screen's menu, on no settings page.
    expect(find.text('Blocked numbers'), findsNothing);
    expect(find.text('Speed dial'), findsNothing);
  });

  testWidgets('each group says its state in one line, and follows it', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    expect(summary('calls'), 'ZT Phone handles your calls');
    expect(summary('protection'), 'Off');
    expect(summary('history'), 'Call history kept: Forever');
    expect(summary('connected'), '0 contacts');

    // Picking a shorter period on the page changes the line.
    await tester.ensureVisible(find.text('Keep call history'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep call history'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30 days'));
    await tester.pumpAndSettle();
    expect(summary('history'), 'Call history kept: 30 days');

    // Every row sits inside the screen, under its group.
    final double top = tester
        .getRect(find.byKey(const ValueKey<String>('group-history')))
        .bottom;
    final Rect row = tester.getRect(
      find.widgetWithText(ListTile, 'Keep call history'),
    );
    expect(row.left, 0);
    expect(row.right, 412);
    expect(row.top, greaterThanOrEqualTo(top));
  });

  testWidgets('the summary names the protection that is on', (
    WidgetTester tester,
  ) async {
    telecom.isDefault = false;
    protection = const CallProtection(blockHidden: true);
    await pump(tester);
    expect(summary('calls'), 'Another app handles calls');
    expect(summary('protection'), isNot('Off'));
    expect(summary('protection'), isNotEmpty);
  });

  testWidgets('search finds rows by name and by other words, and the lists '
      'kept in the home menu', (WidgetTester tester) async {
    await pump(tester);
    expect(found('spam'), <String>[
      'protection: Call protection',
      'protection: Blocked numbers',
    ]);
    expect(found('dual sim'), <String>['calls: SIM for each number']);
    expect(found('widget'), <String>[
      'history: Show details on the home screen',
    ]);
    expect(found('transcript'), <String>['history: Recordings and voicemail']);
    expect(found('speed dial'), <String>['calls: Speed dial']);
    expect(found('nonsense words'), isEmpty);

    // The result for a list opens the list itself.
    final ZtSettingsRow blocked = groups
        .firstWhere((g) => g.id == 'protection')
        .rows
        .firstWhere((ZtSettingsRow r) => r.isElsewhere);
    blocked.onOpen!();
    // Its list is still loading: no waiting for the spinner to stop.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(BlockedNumbersPage), findsOneWidget);
  });

  testWidgets('Hebrew: names, search words, and a small phone at 200% text', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      locale: 'he',
      screen: const Size(320, 480),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    expect(
      <String>[for (final ZtSettingsGroup g in groups) g.title],
      <String>['שיחות', 'חסימה והגנה', 'היסטוריה והקלטות', 'אנשי קשר ויומן'],
    );
    for (final ZtSettingsGroup g in groups) {
      expect(g.summary, isNotEmpty, reason: g.id);
    }
    expect(found('ספאם'), isNotEmpty);
    expect(found('חסומים'), <String>['protection: מספרים חסומים']);
    expect(found('חיוג מהיר'), contains(startsWith('calls:')));
    // Right to left: the switch sits at the left edge.
    final Offset toggle = tester.getCenter(
      find.descendant(
        of: find.byKey(const ValueKey<String>('recents-widget-details')),
        matching: find.byType(Switch),
      ),
    );
    expect(toggle.dx, lessThan(160));
  });
}
