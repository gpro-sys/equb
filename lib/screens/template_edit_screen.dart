/// Create or edit an SMS template with placeholder preview.
library;

import 'package:flutter/material.dart';

import '../app.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../l10n/localized_text.dart';
import '../services/sms_templates.dart';
import '../theme/app_theme.dart';

class TemplateEditScreen extends StatefulWidget {
  const TemplateEditScreen({super.key, this.template});

  final SmsTemplate? template;

  @override
  State<TemplateEditScreen> createState() => _TemplateEditScreenState();
}

class _TemplateEditScreenState extends State<TemplateEditScreen> {
  late final TextEditingController _name;
  late final TextEditingController _body;
  late String _kind;
  late String _language;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.template != null;

  @override
  void initState() {
    super.initState();
    final SmsTemplate? template = widget.template;
    _name = TextEditingController(text: template?.name ?? 'Custom message');
    _body = TextEditingController(text: template?.body ?? '');
    _kind = template?.kind ?? 'custom';
    _language =
        template?.language ?? AppScope.of(context).settings.templateLanguage;
  }

  @override
  void dispose() {
    _name.dispose();
    _body.dispose();
    super.dispose();
  }

  void _insert(String token) {
    final TextEditingValue value = _body.value;
    final int start = value.selection.isValid
        ? value.selection.start
        : value.text.length;
    final int end = value.selection.isValid
        ? value.selection.end
        : value.text.length;
    final String text = value.text.replaceRange(start, end, token);
    _body.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    setState(() {});
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _body.text.trim().isEmpty) {
      setState(() => _error = 'Give the template a name and a message.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await AppScope.of(context).saveTemplate(
        SmsTemplate(
          id: widget.template?.id ?? 0,
          name: _name.text.trim(),
          kind: _kind,
          language: _language,
          body: _body.text.trim(),
          updatedAt: DateTime.now(),
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      setState(() {
        _error = '$error';
        _saving = false;
      });
    }
  }

  Future<void> _delete() async {
    final SmsTemplate template = widget.template!;
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const LocalizedText('Delete this template?'),
        content: LocalizedText('“${template.name}” will be removed.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const LocalizedText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const LocalizedText('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await AppScope.of(context).deleteTemplate(template);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final String preview = renderSms(_body.text, <String, String>{
      'name': 'Abebe',
      'equb_name': 'Merkato Equb',
      'amount': '1,000',
      'cycle': '3',
      'due_date': 'Dec 20, 2026',
      'date': 'Dec 11, 2026',
      'frequency': 'Weekly',
    });
    return Scaffold(
      appBar: AppBar(
        title: LocalizedText(_editing ? 'Edit template' : 'New template'),
        actions: <Widget>[
          if (_editing)
            IconButton(
              tooltip: context.tr('Delete template'),
              onPressed: _saving ? null : _delete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: <Widget>[
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: context.tr('Template name')),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _kind,
                  decoration: InputDecoration(labelText: context.tr('Type')),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem(
                      value: 'receipt',
                      child: LocalizedText('Receipt'),
                    ),
                    DropdownMenuItem(
                      value: 'reminder',
                      child: LocalizedText('Reminder'),
                    ),
                    DropdownMenuItem(
                      value: 'winner',
                      child: LocalizedText('Winner'),
                    ),
                    DropdownMenuItem(
                      value: 'custom',
                      child: LocalizedText('Custom'),
                    ),
                  ],
                  onChanged: (String? value) =>
                      setState(() => _kind = value ?? 'custom'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _language,
                  decoration: InputDecoration(
                    labelText: context.tr('Language'),
                  ),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem(
                      value: 'en',
                      child: LocalizedText('English'),
                    ),
                    DropdownMenuItem(
                      value: 'am',
                      child: LocalizedText('Amharic'),
                    ),
                    DropdownMenuItem(
                      value: 'ti',
                      child: LocalizedText('Tigrinya'),
                    ),
                  ],
                  onChanged: (String? value) =>
                      setState(() => _language = value ?? 'en'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _body,
            minLines: 5,
            maxLines: 10,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: context.tr('Message'),
              alignLabelWithHint: true,
              hintText: context.tr('Hello {name}, your {amount} ETB …'),
            ),
          ),
          const SizedBox(height: 8),
          LocalizedText(
            '${_body.text.length} characters · long messages use multiple SMS parts',
            style: TextStyle(
              fontSize: 11.5,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          LocalizedText(
            'Placeholders',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final String token in smsPlaceholders)
                ActionChip(
                  label: LocalizedText(token),
                  onPressed: () => _insert(token),
                ),
            ],
          ),
          const SizedBox(height: 18),
          LocalizedText(
            'Preview',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
            ),
            child: LocalizedText(
              preview.isEmpty ? 'Your message preview appears here.' : preview,
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: preview.isEmpty
                    ? Theme.of(context).colorScheme.onSurfaceVariant
                    : null,
              ),
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 12),
            LocalizedText(
              _error!,
              style: const TextStyle(
                color: AppTheme.clay,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : LocalizedText(_editing ? 'Save template' : 'Create template'),
          ),
        ),
      ),
    );
  }
}
