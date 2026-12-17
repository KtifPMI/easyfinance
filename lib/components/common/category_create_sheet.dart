import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:provider/provider.dart';
import '../../models/category.dart' as cat;
import '../../store/finance_store.dart';
import '../../theme/theme.dart';
import '../../utils/category_icons.dart';
import '../../utils/translate_category.dart';
import '../../utils/system_categories.dart';
import 'app_button.dart';
import 'app_input.dart';

Future<String?> showCategoryCreateSheet(BuildContext context, {String? initialType}) async {
  final store = context.read<FinanceStore>();
  final nameCtrl = TextEditingController();
  var type = (initialType == 'income') ? 'income' : 'expense';
  String? parentId;
  String? systemId;
  CategoryIconOption? selectedIcon;

  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setInner) {
        selectedIcon ??= kDefaultCategoryIcons.firstWhere(
          (o) => o.logical == (type == 'income' ? 'other_income' : 'other_expense'),
          orElse: () => kDefaultCategoryIcons.first,
        );
        return SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.9,
          child: SingleChildScrollView(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(context.tr('categories.new'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
                  const SizedBox(height: 16),
                  AppInput(label: context.tr('categories.name'), controller: nameCtrl),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: type,
                    decoration: _ddDecoration(context, context.tr('categories.type')),
                    items: [
                      DropdownMenuItem(value: 'expense', child: Text(context.tr('categories.type_expense'))),
                      DropdownMenuItem(value: 'income', child: Text(context.tr('categories.type_income'))),
                    ],
                    onChanged: (v) => setInner(() {
                      type = v!;
                      systemId = null;
                      selectedIcon = kDefaultCategoryIcons.firstWhere(
                        (o) => o.logical == (type == 'income' ? 'other_income' : 'other_expense'),
                        orElse: () => kDefaultCategoryIcons.first,
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    isExpanded: true,
                    initialValue: parentId,
                    decoration: _ddDecoration(context, context.tr('categories.parent')),
                    items: [
                      DropdownMenuItem<String?>(value: null, child: Text(context.tr('categories.no_parent'))),
                      ...store.categories.where((c) => c.type == type && c.isDefault).map((c) => DropdownMenuItem<String?>(
                            value: c.id,
                            child: Text(tCat(context, c.name), overflow: TextOverflow.ellipsis),
                          )),
                    ],
                    onChanged: (v) => setInner(() => parentId = v),
                  ),
                  const SizedBox(height: 12),
                  if (parentId == null)
                    _systemCategoryField(ctx, store, type, systemId, (v) => setInner(() => systemId = v)),
                  const SizedBox(height: 16),
                  _iconPicker(ctx, selectedIcon, (opt) => setInner(() => selectedIcon = opt)),
                  const SizedBox(height: 16),
                  AppButton(
                    title: context.tr('categories.save'),
                    onPressed: () async {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty || selectedIcon == null) return;
                      if (parentId == null && (systemId == null || systemId!.isEmpty)) return;
                      final effectiveSystemId = parentId == null
                          ? systemId
                          : store.categories.where((p) => p.id == parentId).firstOrNull?.systemId;
                      final id = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
                      await store.addCategory(cat.Category(
                        id: id,
                        name: name,
                        type: type,
                        icon: selectedIcon!.logical,
                        color: selectedIcon!.color,
                        parentId: parentId,
                        isDefault: false,
                        systemId: effectiveSystemId,
                      ));
                      if (ctx.mounted) Navigator.pop(ctx, id);
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
  return result;
}

InputDecoration _ddDecoration(BuildContext context, String label) => InputDecoration(
  labelText: label,
  filled: true,
  fillColor: AppColors.cardFor(context),
  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
);

List<cat.Category> _rootCategories(FinanceStore store, String type) =>
    store.categories.where((c) => (c.parentId == null || c.parentId == '0') && c.type == type && !c.isHidden).toList();

Widget _systemCategoryField(BuildContext context, FinanceStore store, String type, String? systemId, ValueChanged<String?> onChanged) {
  final candidates = _rootCategories(store, type);
  final items = candidates.isNotEmpty
      ? candidates.map((c) => DropdownMenuItem<String?>(value: c.systemId, child: Text(c.name, overflow: TextOverflow.ellipsis))).toList()
      : (systemCategories[type] ?? const <int, String>{})
          .entries
          .map((e) => DropdownMenuItem<String?>(value: e.key.toString(), child: Text(e.value, overflow: TextOverflow.ellipsis)))
          .toList();
  final values = <String?>{null, ...items.map((i) => i.value)};
  return DropdownButtonFormField<String?>(
    isExpanded: true,
    initialValue: values.contains(systemId) ? systemId : null,
    decoration: _ddDecoration(context, context.tr('categories.system_category')),
    items: [
      DropdownMenuItem<String?>(value: null, child: Text(context.tr('categories.choose_system'))),
      ...items,
    ],
    onChanged: onChanged,
  );
}

Widget _iconPicker(BuildContext context, CategoryIconOption? selected, ValueChanged<CategoryIconOption> onPick) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(context.tr('categories.icon'), style: Theme.of(context).textTheme.bodySmall!.copyWith(fontWeight: FontWeight.w500, color: AppColors.textSecondaryFor(context))),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: kDefaultCategoryIcons.map((o) {
          final isSel = selected?.catimg == o.catimg;
          final color = _colorFromHex(o.color);
          return GestureDetector(
            onTap: () => onPick(o),
            child: Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: isSel ? color.withValues(alpha: 0.18) : AppColors.cardFor(context),
                border: isSel ? Border.all(color: color, width: 2) : Border.all(color: AppColors.textSecondaryFor(context).withValues(alpha: 0.2)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(o.icon, size: 22, color: color),
            ),
          );
        }).toList(),
      ),
    ],
  );
}

Color _colorFromHex(String hex) {
  final h = hex.replaceFirst('#', '');
  final v = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
  return v != null ? Color(v) : const Color(0xFF6B7280);
}
