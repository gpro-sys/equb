/// Add / edit a member from anywhere in the app.
library;

import 'package:flutter/material.dart';

import '../app.dart';
import '../core/phone.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../l10n/localized_text.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

Future<bool?> showMemberForm(BuildContext context, {Member? member}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext context) => MemberFormSheet(member: member),
  );
}

class MemberFormSheet extends StatefulWidget {
  const MemberFormSheet({super.key, this.member});

  final Member? member;

  @override
  State<MemberFormSheet> createState() => _MemberFormSheetState();
}

class _MemberFormSheetState extends State<MemberFormSheet> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _note;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _saving = false;
  String? _error;

  bool get _editing => widget.member != null;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.member?.fullName ?? '');
    _phone = TextEditingController(text: widget.member?.phone ?? '');
    _note = TextEditingController(text: widget.member?.note ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final AppState state = AppScope.of(context);
    try {
      if (_editing) {
        await state.updateMember(
          widget.member!,
          fullName: _name.text,
          phone: _phone.text,
          note: _note.text,
        );
      } else {
        await state.addMember(
          fullName: _name.text,
          phone: _phone.text,
          note: _note.text,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on DuplicateMemberException catch (duplicate) {
      setState(() {
        _error =
            'This phone number already belongs to ${duplicate.member.fullName}.';
        _saving = false;
      });
    } on EqubValidationException catch (error) {
      setState(() {
        _error = error.message;
        _saving = false;
      });
    } catch (error) {
      setState(() {
        _error = '$error';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final String normalized = normalizePhone(_phone.text);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                LocalizedText(
                  _editing ? 'Edit member' : 'Add member',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                LocalizedText(
                  'Members can join more than one Equb.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _name,
                  autofocus: !_editing,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: context.tr('Full name'),
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                  ),
                  validator: (String? value) =>
                      (value == null || value.trim().isEmpty)
                      ? context.tr('Enter a name.')
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: context.tr('Phone number'),
                    prefixIcon: const Icon(Icons.phone_outlined),
                    helperText: normalized.isEmpty || normalized == _phone.text
                        ? context.tr(
                            'Ethiopian numbers are normalised automatically.',
                          )
                        : context.tr('Saved as $normalized'),
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (String? value) {
                    if (value == null || value.trim().isEmpty) {
                      return context.tr('Enter a phone number.');
                    }
                    if (!isValidPhone(value)) {
                      return context.tr('Enter a valid phone number.');
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _note,
                  textInputAction: TextInputAction.done,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: context.tr('Note (optional)'),
                    hintText: context.tr(
                      'Guarantor, house number, or anything useful',
                    ),
                    prefixIcon: const Icon(Icons.notes_rounded),
                    alignLabelWithHint: true,
                  ),
                  onFieldSubmitted: (_) => _save(),
                ),
                if (_error != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.lateTintFor(context),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: LocalizedText(
                      _error!,
                      style: const TextStyle(
                        color: AppTheme.clay,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.pop(context, false),
                        child: const LocalizedText('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : LocalizedText(
                                _editing ? 'Save changes' : 'Add member',
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
