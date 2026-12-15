import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/widgets/platform_ui.dart';
import '../../../../features/catalog/domain/repositories/catalog_editor.dart';
import '../../../../l10n/l10n.dart';

/// Modal form of the home screen's "Add topic" tile: title and
/// description for a new user topic, saved through the shared catalog
/// repository when confirmed.
class NewTopicForm extends StatefulWidget {
  const NewTopicForm({super.key, required this.catalog});

  final CatalogEditor catalog;

  @override
  State<NewTopicForm> createState() => _NewTopicFormState();
}

class _NewTopicFormState extends State<NewTopicForm> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_title.text.trim().isEmpty) {
      setState(() => _error = context.l10n.addTopicTitleRequired);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await widget.catalog.createTopic(
        _title.text,
        _description.text,
        [],
      );
      final topic = result.valueOrNull;
      if (topic != null) {
        if (mounted) Navigator.pop(context, topic);
      } else if (mounted) {
        setState(() {
          _saving = false;
          _error = context.l10n.createSaveError;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = context.l10n.createSaveError;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _title,
          autofocus: true,
          enabled: !_saving,
          textInputAction: TextInputAction.next,
          style: TextStyle(color: context.colors.primary),
          decoration: devmateFieldDecoration(
            context,
            label: l10n.editTopicNameLabel,
          ),
        ),
        const SizedBox(height: DevmateSpacing.md),
        TextField(
          controller: _description,
          enabled: !_saving,
          maxLines: 2,
          style: TextStyle(color: context.colors.primary),
          decoration: devmateFieldDecoration(
            context,
            label: l10n.editTopicDescLabel,
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: DevmateSpacing.sm),
          Text(
            _error!,
            style: TextStyle(
              color: context.colors.error,
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ],
        const SizedBox(height: DevmateSpacing.lg),
        if (!kIsWeb && Theme.of(context).platform == TargetPlatform.iOS)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(l10n.createAddTopic),
              ),
              const SizedBox(height: DevmateSpacing.sm),
              TextButton(
                onPressed: _saving ? null : () => Navigator.pop(context),
                child: Text(l10n.cancelAction),
              ),
            ],
          )
        else
          Wrap(
            alignment: WrapAlignment.end,
            spacing: DevmateSpacing.sm,
            children: [
              TextButton(
                onPressed: _saving ? null : () => Navigator.pop(context),
                child: Text(l10n.cancelAction),
              ),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(l10n.createAddTopic),
              ),
            ],
          ),
      ],
    );
  }
}
