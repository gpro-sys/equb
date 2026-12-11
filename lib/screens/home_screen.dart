/// Root shell: four finance tabs and their primary actions.
library;

import 'package:flutter/material.dart';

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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Member added to the directory.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: <Widget>[
            Text(_titles[_index]),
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
          label: const Text('New Equb'),
        ),
        1 => FloatingActionButton.extended(
          onPressed: _addMember,
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('Add member'),
        ),
        _ => null,
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (int value) => setState(() => _index = value),
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet_rounded),
            label: 'Equbs',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline_rounded),
            selectedIcon: Icon(Icons.people_rounded),
            label: 'Members',
          ),
          NavigationDestination(
            icon: Icon(Icons.sms_outlined),
            selectedIcon: Icon(Icons.sms_rounded),
            label: 'Messages',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
