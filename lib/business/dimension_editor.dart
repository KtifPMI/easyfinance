import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:provider/provider.dart';
import '../../theme/theme.dart';
import 'data/dimensions_repository.dart';
import 'models/dimension.dart';

class DimensionEditorResult {
  final String action; // save, delete, cancel
  final int? id;
  const DimensionEditorResult(this.action, {this.id});
}

Future<DimensionEditorResult?> showDimensionEditor({
  required BuildContext context,
  Dimension? existing,
  required DimensionType type,
  DimensionGroup? initialGroup,
}) async {
  final repo = context.read<DimensionsRepository>();
  final groups = kDimensionGroupsByType[type]!.toList();
  DimensionGroup group = existing?.group ?? initialGroup ?? groups.first;
  if (!groups.contains(group)) group = groups.first;

  final allKeys = <String>{};
  for (final g in groups) {
    allKeys.addAll(_fieldsFor(g));
  }
  final ctrls = <String, TextEditingController>{};
  for (final k in allKeys) {
    ctrls[k] = TextEditingController(text: _initialField(existing, k));
  }
  final nameCtrl = ctrls['name']!;
  var errorText = '';

  try {
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(context.tr(existing == null ? 'business.create' : 'business.edit')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<DimensionGroup>(
                  isExpanded: true,
                  initialValue: group,
                  decoration: InputDecoration(
                    labelText: context.tr('business.group_label'),
                    filled: true,
                    fillColor: AppColors.cardFor(context),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: [for (final g in groups) DropdownMenuItem(value: g, child: Text(context.tr(g.labelKey)))],
                  onChanged: (v) => setDialogState(() => group = v ?? group),
                ),
                const SizedBox(height: 12),
                ..._fieldInputs(context, group, ctrls, errorText),
              ],
            ),
          ),
          actions: [
            if (existing != null)
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'delete'),
                child: Text(context.tr('common.delete'), style: const TextStyle(color: AppColors.danger)),
              ),
            TextButton(onPressed: () => Navigator.pop(dialogContext, 'cancel'), child: Text(context.tr('common.cancel'))),
            TextButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) {
                  setDialogState(() => errorText = context.tr('business.name_required'));
                  return;
                }
                Navigator.pop(dialogContext, 'save');
              },
              child: Text(context.tr('common.save')),
            ),
          ],
        ),
      ),
    );

    if (action == null || action == 'cancel' || !context.mounted) return null;

    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(context.tr('business.delete_confirm')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(context.tr('common.cancel'))),
            TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(context.tr('common.delete'), style: const TextStyle(color: AppColors.danger))),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return null;
      await repo.delete(existing!.id);
      return DimensionEditorResult('delete', id: existing.id);
    } else {
      final fields = <String, dynamic>{};
      for (final entry in ctrls.entries) {
        final v = entry.value.text.trim();
        if (v.isNotEmpty) fields[entry.key] = v;
      }
      final draft = DimensionDraft(type: type, group: group, name: nameCtrl.text.trim(), fields: fields);
      int? id = existing?.id;
      if (existing == null) {
        id = await repo.create(draft);
      } else {
        await repo.update(existing.id, draft);
      }
      return DimensionEditorResult('save', id: id);
    }
  } on DimensionsException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr(dimensionErrorKey(e.code)))));
    }
    return null;
  } finally {
    final toDispose = ctrls.values.toList();
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      for (final c in toDispose) {
        c.dispose();
      }
    });
  }
}

const List<String> _buyerFields = ['name', 'address', 'phone', 'postponement', 'discount', 'credit_limit', 'group', 'description'];
const List<String> _employeeFields = ['name', 'address', 'phone', 'group', 'salary', 'position', 'description'];
const List<String> _projectFields = ['name', 'group', 'responsible', 'description'];

List<String> _fieldsFor(DimensionGroup g) {
  switch (g) {
    case DimensionGroup.buyers:
    case DimensionGroup.suppliers:
      return _buyerFields;
    case DimensionGroup.employees:
      return _employeeFields;
    case DimensionGroup.projects:
    case DimensionGroup.branch:
    case DimensionGroup.subdivision:
      return _projectFields;
  }
}

String _fieldLabel(BuildContext context, DimensionGroup g, String key) {
  if (key == 'name') {
    return context.tr(g == DimensionGroup.employees ? 'business.field.fio' : 'business.name');
  }
  if (key == 'group') {
    return context.tr(g == DimensionGroup.projects || g == DimensionGroup.branch || g == DimensionGroup.subdivision
        ? 'business.field.group_project'
        : 'business.field.group');
  }
  return context.tr('business.field.$key');
}

String _initialField(Dimension? d, String key) {
  if (d == null) return '';
  if (key == 'name') return d.name;
  return (d.fields[key] as String?) ?? '';
}

List<Widget> _fieldInputs(BuildContext context, DimensionGroup g, Map<String, TextEditingController> ctrls, String errorText) {
  final active = _fieldsFor(g).toSet();
  final out = <Widget>[];
  for (final key in ctrls.keys) {
    final controller = ctrls[key]!;
    final isName = key == 'name';
    out.add(Visibility(
      visible: active.contains(key),
      maintainState: true,
      maintainAnimation: true,
      maintainSize: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          TextField(
            controller: controller,
            maxLength: isName ? 100 : null,
            keyboardType: key == 'phone' ? TextInputType.phone : TextInputType.text,
            decoration: InputDecoration(
              labelText: _fieldLabel(context, g, key),
              errorText: isName && errorText.isNotEmpty ? errorText : null,
              counterText: '',
              filled: true,
              fillColor: AppColors.cardFor(context),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    ));
  }
  return out;
}
