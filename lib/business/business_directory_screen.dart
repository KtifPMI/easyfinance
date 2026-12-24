import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:provider/provider.dart';
import '../../components/common/app_card.dart';
import '../../components/common/screen_scaffold.dart';
import '../../components/common/screen_hint.dart';
import '../../store/finance_store.dart';
import '../../theme/theme.dart';
import 'data/dimensions_repository.dart';
import 'models/dimension.dart';

/// «Справочники» (ТЗ 5.3): Проекты и Контрагенты.
///
/// Список приходит из [DimensionsRepository] (мок или API v2 `dimensions.get`);
/// состояния Loading / Empty / Error SHOW вместо выдуманных цифр.
class BusinessDirectoryScreen extends StatefulWidget {
  const BusinessDirectoryScreen({super.key});

  @override
  State<BusinessDirectoryScreen> createState() => _BusinessDirectoryScreenState();
}

class _BusinessDirectoryScreenState extends State<BusinessDirectoryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  /// Будущие списки: создаются в initState, пересоздаются в [_reload].
  Future<List<Dimension>>? _projects;
  Future<List<Dimension>>? _contractors;

  /// Меняется при каждом [_reload] — заставляет TabBarView пересоздать
  /// FutureBuilder-ы (иначе кешированные страницы показывают старый список).
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    // read() в initState разрешён (в отличие от watch()).
    final repo = context.read<DimensionsRepository>();
    _projects = repo.get(type: DimensionType.project);
    _contractors = repo.get(type: DimensionType.contractor);
  }

  /// Перечитывает оба списка: после создания/удаления и по кнопке «Повторить».
  void _reload() {
    if (!mounted) return;
    final repo = context.read<DimensionsRepository>();
    setState(() {
      _revision++;
      _projects = repo.get(type: DimensionType.project);
      _contractors = repo.get(type: DimensionType.contractor);
    });
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: context.tr('business.directory'),
      forceLogo: true,
      scrollable: false,
      floatingActionButton: FloatingActionButton(
        heroTag: 'business_directory_fab',
        onPressed: () => _showEditor(
          type: _tabCtrl.index == 0 ? DimensionType.project : DimensionType.contractor,
        ),
        child: const Icon(Icons.add),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            ScreenHint(
                hintId: 'business_directory',
                text: context.tr('business.hint.directory')),
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: AppColors.cardFor(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: TabBar(
                controller: _tabCtrl,
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.textSecondaryFor(context),
                indicatorColor: AppColors.primary,
                indicatorSize: TabBarIndicatorSize.label,
                tabs: [
                  Tab(text: context.tr('business.projects')),
                  Tab(text: context.tr('business.contractors')),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                key: ValueKey<int>(_revision),
                controller: _tabCtrl,
                children: [
                  _buildProjects(context),
                  _buildContractors(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProjects(BuildContext context) {
    final store = context.watch<FinanceStore>();
    return FutureBuilder<List<Dimension>>(
      future: _projects,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return _loading(context);
        if (snap.hasError) return _errorView(context, _reload);
        final items = snap.data ?? const <Dimension>[];
        if (items.isEmpty) {
          return _emptyView(context, () => _showEditor(type: DimensionType.project));
        }
        final total = items.fold<double>(0, (s, d) => s + d.expense);
        return ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 96),
          children: [
            _legend(context),
            const SizedBox(height: 8),
            for (final d in items)
              Padding(
                padding: EdgeInsets.only(left: d.depth * 16.0, bottom: 6),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: InkWell(
                    onTap: () => _showDetail(d, DimensionType.project),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: _groupColor(d.group),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(d.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                                      fontWeight: d.depth == 0 ? FontWeight.w700 : FontWeight.w500,
                                      color: AppColors.textFor(context))),
                              const SizedBox(height: 2),
                              Text(context.tr(d.group.labelKey),
                                  style: Theme.of(context).textTheme.bodySmall!.copyWith(
                                      color: AppColors.textSecondaryFor(context))),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(_valueLabel(context, store, d),
                                style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                                    fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
                            if (d.expense > 0 && total > 0)
                              Text('${(d.expense / total * 100).round()}%',
                                  style: Theme.of(context).textTheme.bodySmall!.copyWith(
                                      color: AppColors.textSecondaryFor(context))),
                          ],
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.chevron_right,
                            size: 18, color: AppColors.textSecondaryFor(context)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _legend(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('business.type_legend'),
              style: Theme.of(context)
                  .textTheme
                  .bodySmall!
                  .copyWith(color: AppColors.textSecondaryFor(context))),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _legendItem(context, DimensionGroup.projects),
              _legendItem(context, DimensionGroup.branch),
              _legendItem(context, DimensionGroup.subdivision),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendItem(BuildContext context, DimensionGroup group) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: _groupColor(group), shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(context.tr(group.labelKey),
            style: Theme.of(context)
                .textTheme
                .bodySmall!
                .copyWith(color: AppColors.textFor(context))),
      ],
    );
  }

  Widget _buildContractors(BuildContext context) {
    final store = context.watch<FinanceStore>();
    return FutureBuilder<List<Dimension>>(
      future: _contractors,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return _loading(context);
        if (snap.hasError) return _errorView(context, _reload);
        final items = snap.data ?? const <Dimension>[];
        if (items.isEmpty) {
          return _emptyView(context, () => _showEditor(type: DimensionType.contractor));
        }
        return ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 96),
          children: [
            for (final d in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: InkWell(
                    onTap: () => _showDetail(d, DimensionType.contractor),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: _groupColor(d.group).withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(_groupIcon(d.group),
                              size: 20, color: _groupColor(d.group)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(d.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textFor(context))),
                              const SizedBox(height: 2),
                              Text(
                                '${context.tr(d.group.labelKey)}${d.phone.isEmpty ? '' : ' · ${d.phone}'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall!
                                    .copyWith(color: AppColors.textSecondaryFor(context)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(_valueLabel(context, store, d),
                            style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                                fontWeight: FontWeight.w600,
                                color: d.expense > 0 ? AppColors.expense : AppColors.textSecondaryFor(context))),
                      ],
                    ),
                  ),
                ),
              ),
            AppCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 18, color: AppColors.textSecondaryFor(context)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(context.tr('business.contractor_card_hint'),
                        style: Theme.of(context).textTheme.bodySmall!.copyWith(
                            color: AppColors.textSecondaryFor(context), height: 1.4)),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// Сумма из мока или количество операций с реального сервера.
  String _valueLabel(BuildContext context, FinanceStore store, Dimension d) {
    if (d.expense > 0) return store.fmt(d.expense);
    if (d.usage > 0) return '${d.usage} ${context.tr('business.usage')}';
    return '—';
  }

  Color _groupColor(DimensionGroup group) {
    switch (group) {
      case DimensionGroup.subdivision:
        return AppColors.transfer;
      case DimensionGroup.branch:
        return AppColors.warning;
      case DimensionGroup.suppliers:
        return AppColors.expense;
      case DimensionGroup.employees:
        return AppColors.warning;
      case DimensionGroup.buyers:
        return AppColors.success;
      case DimensionGroup.projects:
        return AppColors.primary;
    }
  }

  IconData _groupIcon(DimensionGroup group) {
    switch (group) {
      case DimensionGroup.suppliers:
        return Icons.local_shipping_outlined;
      case DimensionGroup.employees:
        return Icons.badge_outlined;
      case DimensionGroup.buyers:
        return Icons.shopping_cart_outlined;
      default:
        return Icons.handshake_outlined;
    }
  }

  Widget _loading(BuildContext context) => const Center(
        child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
      );

  Widget _errorView(BuildContext context, VoidCallback onRetry) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 40, color: AppColors.textSecondaryFor(context)),
            const SizedBox(height: 12),
            Text(context.tr('business.error.generic'), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: onRetry,
              child: Text(context.tr('business.error.retry')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyView(BuildContext context, VoidCallback onCreate) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.folder_open_outlined, size: 40, color: AppColors.textSecondaryFor(context)),
            const SizedBox(height: 12),
            Text(context.tr('business.empty'), textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(context.tr('business.empty_hint'),
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall!
                    .copyWith(color: AppColors.textSecondaryFor(context))),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: onCreate, child: Text(context.tr('business.create'))),
          ],
        ),
      ),
    );
  }

  /// Один диалог на создание и редактирование. `existing == null` → создание.
  /// Набор полей полностью повторяет сайт (ContractorGroup / ProjectsGroup).
  Future<void> _showDetail(Dimension d, DimensionType type) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        final fields = _fieldsFor(d.group).where((k) => k != 'name').toList();
        final entries = <MapEntry<String, String>>[];
        for (final k in fields) {
          final v = d.fields[k];
          if (v == null) continue;
          final s = v.toString().trim();
          if (s.isEmpty) continue;
          entries.add(MapEntry(k, s));
        }
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: AppColors.borderFor(context), borderRadius: BorderRadius.circular(2)))),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 48, height: 48,
                      decoration: BoxDecoration(color: _groupColor(d.group).withValues(alpha: 0.15), shape: BoxShape.circle),
                      child: Icon(_groupIcon(d.group), color: _groupColor(d.group)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(d.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(context.tr(d.group.labelKey), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondaryFor(context))),
                      ]),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Builder(builder: (ctx) {
                  final store = ctx.read<FinanceStore>();
                  final ops = store.operations.where((o) => !o.isDeleted && store.getTagsForOperation(o).contains(d.name)).toList();
                  final localCount = ops.length;
                  double localSum = 0;
                  for (final o in ops) {
                    if (o.type == 'income') localSum += o.amount;
                    if (o.type == 'expense') localSum -= o.amount;
                  }
                  final count = d.usage > 0 ? d.usage : localCount;
                  final amountText = d.expense > 0
                      ? store.fmt(d.expense)
                      : (localCount > 0 ? store.fmt(localSum.abs()) : '-');
                  return Row(children: [
                    Expanded(child: _detailStat(context, context.tr('calendar.operations'), count > 0 ? '$count' : '-')),
                    const SizedBox(width: 8),
                    Expanded(child: _detailStat(context, context.tr('operations.amount'), amountText)),
                  ]);
                }),
                if (entries.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  for (final e in entries) Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 130, child: Text(_fieldLabel(context, d.group, e.key), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondaryFor(context)))),
                      Expanded(child: Text(e.value, style: Theme.of(context).textTheme.bodyMedium)),
                    ]),
                  ),
                ],
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(ctx, 'operations'),
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: Text(context.tr('calendar.operations')),
                  ),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.pop(ctx, 'edit'),
                      icon: const Icon(Icons.edit_outlined),
                      label: Text(context.tr('business.edit')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.pop(ctx, 'delete'),
                      icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                      label: Text(context.tr('common.delete'), style: const TextStyle(color: AppColors.danger)),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) return;
    if (action == 'operations') {
      Navigator.pushNamed(context, '/operations', arguments: <String, dynamic>{
        'tagName': d.name,
        'tagId': d.tagId,
      });
      return;
    }
    if (action == 'edit') {
      await _showEditor(existing: d, type: type);
      return;
    }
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
      if (confirmed != true || !mounted) return;
      try {
        await context.read<DimensionsRepository>().delete(d.id);
        if (!mounted) return;
        _reload();
      } on DimensionsException catch (e) {
        if (mounted) _toast(context, context.tr(dimensionErrorKey(e.code)));
      }
    }
  }

  Widget _detailStat(BuildContext context, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardFor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderFor(context)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondaryFor(context))),
        const SizedBox(height: 4),
        Text(value, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
      ]),
    );
  }

  Future<void> _showEditor({Dimension? existing, required DimensionType type}) async {
    final repo = context.read<DimensionsRepository>();
    final groups = kDimensionGroupsByType[type]!.toList();
    DimensionGroup group = existing?.group ?? groups.first;

    // Контроллеры создаём ОДИН раз для всех возможных полей — dispose внутри
    // onChanged ломает Flutter (_dependents.isEmpty) при смене группы.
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
    final expandedFields = <String>{};

    try {
      final action = await showDialog<String>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => Dialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 620, maxHeight: MediaQuery.of(dialogContext).size.height * 0.88),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr(existing == null ? 'business.create' : 'business.edit'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    Flexible(
                      child: SingleChildScrollView(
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
                              items: [
                                for (final g in groups)
                                  DropdownMenuItem(value: g, child: Text(context.tr(g.labelKey))),
                              ],
                              onChanged: (v) {
                                setDialogState(() => group = v ?? group);
                              },
                            ),
                            const SizedBox(height: 12),
                            ..._fieldInputs(context, group, ctrls, errorText, expandedFields, setDialogState),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (existing != null)
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext, 'delete'),
                            child: Text(context.tr('common.delete'), style: const TextStyle(color: AppColors.danger)),
                          ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, 'cancel'),
                          child: Text(context.tr('common.cancel')),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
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
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      if (action == null || action == 'cancel' || !mounted) return;

      if (action == 'delete') {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(context.tr('business.delete_confirm')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(context.tr('common.cancel')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(context.tr('common.delete'),
                    style: const TextStyle(color: AppColors.danger)),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
        await repo.delete(existing!.id);
      } else {
        final fields = <String, dynamic>{};
        for (final entry in ctrls.entries) {
          final v = entry.value.text.trim();
          // name обязательно кладём в fields — сайт читает имя оттуда,
          // иначе в выпадающем списке контрагентов будет «undefined».
          if (v.isNotEmpty) fields[entry.key] = v;
        }
        final draft = DimensionDraft(
          type: type,
          group: group,
          name: nameCtrl.text.trim(),
          fields: fields,
        );
        if (existing == null) {
          await repo.create(draft);
        } else {
          await repo.update(existing.id, draft);
        }
      }

      if (!mounted) return;
      _reload();
    } on DimensionsException catch (e) {
      if (mounted) _toast(context, context.tr(dimensionErrorKey(e.code)));
    } finally {
      final toDispose = ctrls.values.toList();
      Future<void>.delayed(const Duration(milliseconds: 400), () {
        for (final c in toDispose) {
          c.dispose();
        }
      });
    }
  }

  /// Поля по группе — точная копия сайтовских схем ContractorGroup/ProjectsGroup.
  static const List<String> _buyerFields = [
    'name', 'address', 'phone', 'postponement', 'discount', 'credit_limit', 'group', 'description'
  ];
  static const List<String> _employeeFields = [
    'name', 'address', 'phone', 'group', 'salary', 'position', 'description'
  ];
  static const List<String> _projectFields = [
    'name', 'group', 'responsible', 'description'
  ];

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
          ? 'business.field.group_project' : 'business.field.group');
    }
    return context.tr('business.field.$key');
  }

  String _initialField(Dimension? d, String key) {
    if (d == null) return '';
    if (key == 'name') return d.name;
    return (d.fields[key] as String?) ?? '';
  }

  /// Все поля создаются ОДИН раз и остаются в дереве навсегда.
  /// При смене группы меняется только visible — иначе Flutter роняет
  /// InputDecorator (_dependents.isEmpty) при удалении полей из дерева.
  List<Widget> _fieldInputs(
    BuildContext context,
    DimensionGroup g,
    Map<String, TextEditingController> ctrls,
    String errorText,
    Set<String> expanded,
    void Function(void Function()) setDialogState,
  ) {
    final active = _fieldsFor(g).toSet();
    final out = <Widget>[];
    for (final key in ctrls.keys) {
      final controller = ctrls[key]!;
      final isName = key == 'name';
      final isMultiline = !isName && key != 'phone';
      final isExpanded = expanded.contains(key);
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
              minLines: isName ? 1 : (isExpanded ? 6 : 1),
              maxLines: isName ? 1 : (isExpanded ? 12 : 4),
              keyboardType: key == 'phone' ? TextInputType.phone : (isName ? TextInputType.text : TextInputType.multiline),
              decoration: InputDecoration(
                labelText: _fieldLabel(context, g, key),
                errorText: isName && errorText.isNotEmpty ? errorText : null,
                counterText: '',
                filled: true,
                fillColor: AppColors.cardFor(context),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                suffixIcon: !isMultiline
                    ? null
                    : IconButton(
                        tooltip: isExpanded ? null : null,
                        icon: Icon(isExpanded ? Icons.unfold_less : Icons.unfold_more, size: 20),
                        onPressed: () {
                          setDialogState(() {
                            if (isExpanded) {
                              expanded.remove(key);
                            } else {
                              expanded.add(key);
                            }
                          });
                        },
                      ),
              ),
            ),
          ],
        ),
      ));
    }
    return out;
  }

  void _toast(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
    );
  }
}
