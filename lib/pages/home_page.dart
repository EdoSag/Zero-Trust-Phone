import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zerotrust_phone/pages/blocked_numbers_page.dart';
import 'package:zerotrust_phone/pages/speed_dial_page.dart';
import 'package:zerotrust_phone/pages/call_stats_page.dart';
import 'package:zerotrust_phone/pages/contacts_page.dart';
import 'package:zerotrust_phone/pages/dialpad_page.dart';
import 'package:zerotrust_phone/pages/favorites_page.dart';
import 'package:zerotrust_phone/pages/recents_page.dart';
import 'package:zerotrust_phone/pages/settings_page.dart';
import 'package:zerotrust_phone/telecom/telecom.dart';
import 'package:zerotrust_phone/l10n/l10n.dart';

enum HomeTab { favorites, recents, contacts }

/// The tab on show; the missed-call notification switches it to Recents.
final homeTabProvider = NotifierProvider<HomeTabController, HomeTab>(
  HomeTabController.new,
);

class HomeTabController extends Notifier<HomeTab> {
  @override
  HomeTab build() => HomeTab.recents;

  void show(HomeTab tab) => state = tab;
}

/// Favorites, Recents and Contacts, with search and the dialpad button.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openDialpad([String number = '']) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => DialpadPage(initialNumber: number)),
  );

  @override
  Widget build(BuildContext context) {
    final HomeTab tab = ref.watch(homeTabProvider);
    final bool searching = _query.isNotEmpty;
    // On Recents the search filters the call history (P4); elsewhere it
    // finds contacts.
    final Widget body = searching
        ? (tab == HomeTab.recents
              ? RecentsPage(query: _query)
              : ContactsPage(query: _query))
        : IndexedStack(
            index: tab.index,
            children: const <Widget>[
              FavoritesPage(),
              RecentsPage(),
              ContactsPage(),
            ],
          );

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: SearchBar(
          controller: _search,
          hintText: tab == HomeTab.recents
              ? context.l10n.searchCalls
              : context.l10n.searchContacts,
          leading: const Icon(Icons.search),
          elevation: const WidgetStatePropertyAll<double>(0),
          onChanged: (String v) => setState(() => _query = v.trim()),
          trailing: <Widget>[
            if (searching)
              IconButton(
                tooltip: context.l10n.clearSearch,
                icon: const Icon(Icons.close),
                onPressed: () => setState(() {
                  _search.clear();
                  _query = '';
                }),
              ),
          ],
        ),
        actions: <Widget>[
          // P28: the stats sit beside the call history they describe.
          if (tab == HomeTab.recents)
            IconButton(
              tooltip: context.l10n.callStats,
              icon: const Icon(Icons.insights_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const CallStatsPage()),
              ),
            ),
          IconButton(
            tooltip: context.l10n.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PhoneSettingsPage(),
              ),
            ),
          ),
          // The lists a person manages: next to the calls, not in settings.
          PopupMenuButton<Widget>(
            key: const ValueKey<String>('home-menu'),
            tooltip: context.l10n.moreOptions,
            onSelected: (Widget page) => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => page)),
            itemBuilder: (BuildContext context) => <PopupMenuEntry<Widget>>[
              PopupMenuItem<Widget>(
                value: const BlockedNumbersPage(),
                child: ListTile(
                  leading: const Icon(Icons.block),
                  title: Text(context.l10n.blockedNumbers),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem<Widget>(
                value: const SpeedDialPage(),
                child: ListTile(
                  leading: const Icon(Icons.speed),
                  title: Text(context.l10n.speedDial),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          const ReturnToCallBar(),
          const DefaultDialerBanner(),
          Expanded(child: body),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'dial',
        tooltip: context.l10n.dialpad,
        onPressed: _openDialpad,
        child: const Icon(Icons.dialpad),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab.index,
        onDestinationSelected: (int i) {
          ref.read(homeTabProvider.notifier).show(HomeTab.values[i]);
          setState(() {
            _search.clear();
            _query = '';
          });
          if (HomeTab.values[i] == HomeTab.recents) {
            ref.read(telecomProvider).markMissedSeen().ignore();
          }
        },
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: const Icon(Icons.star_outline),
            selectedIcon: const Icon(Icons.star),
            label: context.l10n.favorites,
          ),
          NavigationDestination(
            icon: const Icon(Icons.history),
            label: context.l10n.recents,
          ),
          NavigationDestination(
            icon: const Icon(Icons.contacts_outlined),
            selectedIcon: const Icon(Icons.contacts),
            label: context.l10n.contacts,
          ),
        ],
      ),
    );
  }
}

/// Asks to become the default Phone app, which the in-call screen, call
/// history and blocking need.
class DefaultDialerBanner extends ConsumerWidget {
  const DefaultDialerBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Telecom telecom = ref.watch(telecomProvider);
    if (!telecom.isSupported) return const SizedBox.shrink();
    final bool isDefault = ref.watch(defaultDialerProvider).value ?? true;
    if (isDefault) {
      final bool alertsOk = ref.watch(callAlertsReadyProvider).value ?? true;
      if (alertsOk) return const SizedBox.shrink();
      return MaterialBanner(
        leading: const Icon(Icons.notifications_off_outlined),
        content: Text(context.l10n.callAlertsOff),
        actions: <Widget>[
          TextButton(
            onPressed: () async {
              // Asks for the notification permission first; if it was
              // refused before, opens the system setting instead.
              await telecom.requestPermissions();
              if (!await telecom.callAlertsReady()) {
                await telecom.fixCallAlerts();
              }
              ref.invalidate(callAlertsReadyProvider);
            },
            child: Text(context.l10n.allow),
          ),
        ],
      );
    }
    return MaterialBanner(
      leading: const Icon(Icons.phone_in_talk_outlined),
      content: Text(context.l10n.makeDefault),
      actions: <Widget>[
        TextButton(
          onPressed: () async {
            final bool ok = await telecom.requestDefaultDialer();
            if (ok) await telecom.requestPermissions();
            ref.invalidate(defaultDialerProvider);
            ref.invalidate(callLogProvider);
          },
          child: Text(context.l10n.setAsDefault),
        ),
      ],
    );
  }
}

/// A green bar on top while a call is in progress: tapping it brings the
/// call screen back, so it is never lost behind the dialer.
class ReturnToCallBar extends ConsumerStatefulWidget {
  const ReturnToCallBar({super.key});

  @override
  ConsumerState<ReturnToCallBar> createState() => _ReturnToCallBarState();
}

class _ReturnToCallBarState extends ConsumerState<ReturnToCallBar> {
  late final Telecom _telecom = ref.read(telecomProvider);

  @override
  void initState() {
    super.initState();
    if (_telecom.isSupported) _telecom.refreshCall();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _telecom.callInProgress,
      builder: (BuildContext context, bool inCall, _) {
        if (!inCall) return const SizedBox.shrink();
        const Color green = Color(0xFF1E8E3E);
        return Material(
          color: green,
          child: InkWell(
            onTap: _telecom.openCallScreen,
            child: SafeArea(
              top: false,
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.phone_in_talk, color: Colors.white),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.l10n.returnToCall,
                        style: Theme.of(
                          context,
                        ).textTheme.titleSmall?.copyWith(color: Colors.white),
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: Colors.white),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
