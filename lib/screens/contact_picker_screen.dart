/// Multi-select phonebook import backed by the native contacts channel.
library;

import 'package:flutter/material.dart';

import '../app.dart';
import '../core/phone.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../l10n/localized_text.dart';
import '../services/native_bridge.dart';
import '../state/app_state.dart';
import '../widgets/app_snack.dart';
import '../widgets/finance_widgets.dart';

/// Opens [ContactPickerScreen], saves valid non-duplicate contacts as members,
/// shows a summary toast, and returns the IDs of the newly created members.
Future<List<int>> importMembersFromContacts(BuildContext context) async {
  final AppState state = AppScope.of(context);
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  final List<ContactRecord>? chosen = await Navigator.of(context)
      .push<List<ContactRecord>>(
        MaterialPageRoute<List<ContactRecord>>(
          builder: (_) => const ContactPickerScreen(),
        ),
      );
  if (chosen == null || chosen.isEmpty) return <int>[];
  final List<int> addedIds = <int>[];
  int skipped = 0;
  for (final ContactRecord contact in chosen) {
    final String phone = contact.phones.firstWhere(
      isValidPhone,
      orElse: () => '',
    );
    if (phone.isEmpty) {
      skipped++;
      continue;
    }
    try {
      final int id = await state.addMember(
        fullName: contact.name,
        phone: phone,
      );
      addedIds.add(id);
    } on DuplicateMemberException {
      skipped++;
    } catch (_) {
      skipped++;
    }
  }
  final int imported = addedIds.length;
  showAppSnackOn(
    messenger,
    LocalizedText(
      skipped == 0
          ? '$imported ${imported == 1 ? 'contact' : 'contacts'} imported.'
          : '$imported imported · $skipped skipped (already saved or invalid).',
    ),
  );
  return addedIds;
}

class ContactPickerScreen extends StatefulWidget {
  const ContactPickerScreen({super.key});

  @override
  State<ContactPickerScreen> createState() => _ContactPickerScreenState();
}

class _ContactPickerScreenState extends State<ContactPickerScreen> {
  bool _loading = true;
  bool _unsupported = false;
  bool _denied = false;
  String? _error;
  List<ContactRecord> _contacts = <ContactRecord>[];
  final Set<String> _selected = <String>{};
  String _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  AppState get _state => AppScope.of(context);

  Future<void> _load({bool ask = false}) async {
    setState(() {
      _loading = true;
      _denied = false;
      _unsupported = false;
      _error = null;
    });
    if (!_state.native.isAndroid) {
      setState(() {
        _unsupported = true;
        _loading = false;
      });
      return;
    }
    try {
      bool granted = await _state.native.hasContactsPermission();
      if (!granted && ask) {
        granted = await _state.native.requestContactsPermission();
      }
      if (!granted && !ask) {
        setState(() {
          _denied = true;
          _loading = false;
        });
        return;
      }
      if (!granted) {
        setState(() {
          _denied = true;
          _loading = false;
        });
        return;
      }
      final List<ContactRecord> contacts = List<ContactRecord>.of(
        await _state.native.listContacts(),
      );
      contacts.sort(
        (ContactRecord a, ContactRecord b) =>
            a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      if (!mounted) return;
      setState(() {
        _contacts = contacts;
        _loading = false;
      });
    } on NativeFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  List<ContactRecord> get _visible {
    final String query = _search.trim().toLowerCase();
    final List<ContactRecord> valid = _contacts.where((ContactRecord contact) {
      return contact.phones.any(isValidPhone);
    }).toList();
    if (query.isEmpty) return valid;
    return valid.where((ContactRecord contact) {
      return contact.name.toLowerCase().contains(query) ||
          contact.phones.any(
            (String phone) => displayPhone(phone).contains(query),
          );
    }).toList();
  }

  void _toggle(ContactRecord contact) {
    setState(() {
      if (_selected.contains(contact.id)) {
        _selected.remove(contact.id);
      } else {
        _selected.add(contact.id);
      }
    });
  }

  void _toggleAll() {
    final List<ContactRecord> visible = _visible;
    setState(() {
      if (visible.every((ContactRecord c) => _selected.contains(c.id))) {
        _selected.removeAll(visible.map((ContactRecord c) => c.id));
      } else {
        _selected.addAll(visible.map((ContactRecord c) => c.id));
      }
    });
  }

  void _confirm() {
    final List<ContactRecord> chosen = _contacts
        .where((ContactRecord c) => _selected.contains(c.id))
        .toList();
    Navigator.pop(context, chosen);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const LocalizedText('Import contacts'),
        actions: <Widget>[
          if (!_loading && _visible.isNotEmpty)
            TextButton(
              onPressed: _toggleAll,
              child: LocalizedText(
                _visible.every((ContactRecord c) => _selected.contains(c.id))
                    ? 'Clear'
                    : 'Select all',
              ),
            ),
        ],
      ),
      body: _body(),
      bottomNavigationBar: _selected.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  onPressed: _confirm,
                  child: LocalizedText(
                    'Import ${_selected.length} ${_selected.length == 1 ? 'contact' : 'contacts'}',
                  ),
                ),
              ),
            ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_unsupported) {
      return EmptyState(
        icon: Icons.contacts_outlined,
        title: 'Phonebook import needs Android',
        message:
            'Add members manually on this device. On Android, you can import '
            'several people from your phonebook in one go.',
        action: OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const LocalizedText('Add manually'),
        ),
      );
    }
    if (_denied) {
      return EmptyState(
        icon: Icons.lock_outline_rounded,
        title: 'Contacts permission needed',
        message:
            'Allow contacts access to pick names and phone numbers from your '
            'phonebook. Nothing leaves this device.',
        action: FilledButton(
          onPressed: () => _load(ask: true),
          child: const LocalizedText('Allow contacts'),
        ),
      );
    }
    if (_error != null) {
      return EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Could not read contacts',
        message: _error!,
        action: FilledButton(
          onPressed: () => _load(ask: true),
          child: const LocalizedText('Try again'),
        ),
      );
    }
    final List<ContactRecord> visible = _visible;
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            onChanged: (String value) => setState(() => _search = value),
            decoration: InputDecoration(
              hintText: context.tr('Search phonebook'),
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? const EmptyState(
                  icon: Icons.person_search_outlined,
                  title: 'No contacts found',
                  message: 'Try a different search.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (BuildContext context, int index) {
                    final ContactRecord contact = visible[index];
                    final String phone = contact.phones.firstWhere(
                      isValidPhone,
                      orElse: () => contact.primaryPhone,
                    );
                    final bool selected = _selected.contains(contact.id);
                    return ListTile(
                      onTap: () => _toggle(contact),
                      leading: MemberAvatar(
                        initials: _initials(contact.name),
                        seed: contact.name,
                      ),
                      title: LocalizedText(
                        contact.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: LocalizedText(displayPhone(phone)),
                      trailing: Checkbox(
                        value: selected,
                        onChanged: (_) => _toggle(contact),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  String _initials(String name) {
    final List<String> parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1))
        .toUpperCase();
  }
}
