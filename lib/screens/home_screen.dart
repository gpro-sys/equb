/// Root shell: four finance tabs and their primary actions.
library;

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/localized_text.dart';
import '../widgets/app_snack.dart';
import '../widgets/member_form_sheet.dart';
import 'create_equb_screen.dart';
import 'equbs_tab.dart';
import 'members_tab.dart';
import 'messages_tab.dart';
import 'settings_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  static const List<String> _titles = <String>[
    'Equb Ledger',
    'Members',
    'Messages',
    'Settings',
  ];

  Future<void> _newEqub() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => const CreateEqubScreen(),
      ),
    );
  }

  Future<void> _addMember() async {
    final bool? saved = await showMemberForm(context);
    if (saved == true && mounted) {
      showAppSnack(context, LocalizedText('Member added to the directory.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: <Widget>[
            Expanded(
              child: LocalizedText(
                _titles[_index],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_index == 0) ...<Widget>[
              const SizedBox(width: 8),
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Color(0xFFB7791F),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
      body: IndexedStack(
        index: _index,
        children: const <Widget>[
          EqubsTab(),
          MembersTab(),
          MessagesTab(),
          SettingsTab(),
        ],
      ),
      floatingActionButton: switch (_index) {
        0 => FloatingActionButton.extended(
          onPressed: _newEqub,
          icon: const Icon(Icons.add_rounded),
          label: const LocalizedText('New Equb'),
        ),
        1 => FloatingActionButton.extended(
          onPressed: _addMember,
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const LocalizedText('Add member'),
        ),
        _ => null,
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (int value) => setState(() => _index = value),
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: const Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: const Icon(Icons.account_balance_wallet_rounded),
            label: context.tr('Equbs'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.people_outline_rounded),
            selectedIcon: const Icon(Icons.people_rounded),
            label: context.tr('Members'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.sms_outlined),
            selectedIcon: const Icon(Icons.sms_rounded),
            label: context.tr('Messages'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.tune_outlined),
            selectedIcon: const Icon(Icons.tune_rounded),
            label: context.tr('Settings'),
          ),
        ],
      ),
    );
  }
}
