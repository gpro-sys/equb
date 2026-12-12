/// Member directory: manual add, phonebook import, history and archive.
library;

import 'package:flutter/material.dart';

import '../app.dart';
import '../core/phone.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../l10n/localized_text.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snack.dart';
import '../widgets/finance_widgets.dart';
import '../widgets/member_form_sheet.dart';
import 'contact_picker_screen.dart';

class MembersTab extends StatefulWidget {
  const MembersTab({super.key});

  @override
  State<MembersTab> createState() => _MembersTabState();
}

class _MembersTabState extends State<MembersTab> {
  final TextEditingController _search = TextEditingController();
  bool _showArchived = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _importContacts() async {
    final AppState state = AppScope.of(context);
    final List<ContactRecord>? chosen = await Navigator.of(context)
        .push<List<ContactRecord>>(
          MaterialPageRoute<List<ContactRecord>>(
            builder: (_) => const ContactPickerScreen(),
          ),
        );
    if (chosen == null || chosen.isEmpty || !mounted) return;
    int imported = 0;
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
        await state.addMember(fullName: contact.name, phone: phone);
        imported++;
      } on DuplicateMemberException {
        skipped++;
      } catch (_) {
        skipped++;
      }
    }
    if (!mounted) return;
    showAppSnack(
      context,
      LocalizedText(
        skipped == 0
            ? '$imported ${imported == 1 ? 'contact' : 'contacts'} imported.'
            : '$imported imported · $skipped skipped (already saved or invalid).',
      ),
    );
  }

  Future<void> _openMember(Member member) async {
    final AppState state = AppScope.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        final List<EqubGroup> equbs = state.groupsForMember(member.id);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    MemberAvatar(
                      initials: member.initials,
                      seed: member.fullName,
                      size: 54,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          LocalizedText(
                            member.fullName,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          LocalizedText(
                            displayPhone(member.phone),
                            style: TextStyle(
                              fontSize: 13,
                              color: Theme.of(
                                sheetContext,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (member.archived)
                      const StatusPill(
                        label: 'Archived',
                        tone: PillTone.neutral,
                      ),
                  ],
                ),
                if (member.note != null && member.note!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        sheetContext,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: LocalizedText(
                      member.note!,
                      style: const TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                const SectionHeader(title: 'Equbs joined'),
                if (equbs.isEmpty)
                  LocalizedText(
                    'Not in any Equb yet.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(
                        sheetContext,
                      ).colorScheme.onSurfaceVariant,
                    ),
                  )
                else
                  for (final EqubGroup group in equbs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.savings_outlined,
                            size: 18,
                            color: AppTheme.gold,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: LocalizedText(
                              group.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          LocalizedText(
                            _shareFor(state, group, member),
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(
                                sheetContext,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          Navigator.pop(sheetContext);
                          await showMemberForm(context, member: member);
                        },
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const LocalizedText('Edit'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          Navigator.pop(sheetContext);
                          await _setArchived(member, !member.archived);
                        },
                        icon: Icon(
                          member.archived
                              ? Icons.unarchive_outlined
                              : Icons.archive_outlined,
                          size: 18,
                        ),
                        label: LocalizedText(
                          member.archived ? 'Restore' : 'Archive',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _shareFor(AppState state, EqubGroup group, Member member) {
    for (final Membership membership in state.membershipsFor(group.id)) {
      if (membership.memberId == member.id) return membership.shareLabel;
    }
    return '';
  }

  Future<void> _setArchived(Member member, bool archived) async {
    if (archived) {
      final bool? confirm = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: LocalizedText('Archive ${member.fullName}?'),
          content: const LocalizedText(
            'Archived members stay in past Equb records but are hidden from new '
            'groups. You can restore them later.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const LocalizedText('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const LocalizedText('Archive'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }
    await AppScope.of(context).setMemberArchived(member, archived: archived);
    if (!mounted) return;
    showAppSnack(
      context,
      LocalizedText(archived ? 'Member archived.' : 'Member restored.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final String query = _search.text.trim().toLowerCase();
    final List<Member> visible = state.members.where((Member member) {
      if (member.archived && !_showArchived) return false;
      if (query.isEmpty) return true;
      return member.fullName.toLowerCase().contains(query) ||
          displayPhone(member.phone).contains(query);
    }).toList();
    final int activeCount = state.members
        .where((Member member) => !member.archived)
        .length;
    final int archivedCount = state.members.length - activeCount;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: LocalizedText(
                '$activeCount ${activeCount == 1 ? 'member' : 'members'}',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            StatusPill(
              label: '$archivedCount archived',
              tone: PillTone.neutral,
            ),
          ],
        ),
        const SizedBox(height: 10),
        InfoBanner(
          icon: Icons.contacts_outlined,
          title: 'Bring your phonebook',
          message:
              'Select several contacts at once, then add them to any Equb. '
              'Numbers are normalised to +251 automatically.',
          action: Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _importContacts,
              icon: const Icon(Icons.download_outlined, size: 18),
              label: const LocalizedText('Import contacts'),
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: context.tr('Search name or phone'),
            prefixIcon: const Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: 12),
        if (state.members.isEmpty)
          EmptyState(
            icon: Icons.people_outline_rounded,
            title: 'No members yet',
            message:
                'Add the people who join your Equbs. Their phone numbers power '
                'receipts and reminders.',
            action: FilledButton.icon(
              onPressed: () => showMemberForm(context),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const LocalizedText('Add a member'),
            ),
          )
        else if (visible.isEmpty)
          const EmptyState(
            icon: Icons.person_search_outlined,
            title: 'No matches',
            message: 'Try a different name or phone number.',
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                for (int i = 0; i < visible.length; i++) ...<Widget>[
                  if (i > 0) const Divider(height: 1),
                  _MemberTile(
                    member: visible[i],
                    equbCount: state.groupsForMember(visible[i].id).length,
                    onTap: () => _openMember(visible[i]),
                  ),
                ],
              ],
            ),
          ),
        if (archivedCount > 0) ...<Widget>[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => setState(() => _showArchived = !_showArchived),
            icon: Icon(
              _showArchived
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 18,
            ),
            label: LocalizedText(
              _showArchived
                  ? 'Hide archived'
                  : 'Show archived ($archivedCount)',
            ),
          ),
        ],
      ],
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.member,
    required this.equbCount,
    required this.onTap,
  });

  final Member member;
  final int equbCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: MemberAvatar(initials: member.initials, seed: member.fullName),
      title: LocalizedText(
        member.fullName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
      ),
      subtitle: LocalizedText(
        displayPhone(member.phone),
        style: const TextStyle(fontSize: 12.5),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (member.archived)
            const StatusPill(label: 'Archived', tone: PillTone.neutral)
          else
            StatusPill(
              label: '$equbCount ${equbCount == 1 ? 'Equb' : 'Equbs'}',
              tone: equbCount == 0 ? PillTone.neutral : PillTone.gold,
            ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, size: 20),
        ],
      ),
    );
  }
}
