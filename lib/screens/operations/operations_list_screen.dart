import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../business/data/dimensions_repository.dart';
import '../../business/models/dimension.dart';
import '../../business/business_mode.dart';
import '../../components/common/expandable_fab.dart';
import '../../components/common/screen_hint.dart';
import '../../components/common/screen_scaffold.dart';
import '../../components/operations/operation_list_item.dart';
import '../../models/operation.dart';
import '../../store/finance_store.dart';
import '../../theme/theme.dart';
import '../../utils/color_utils.dart';
import '../../utils/format.dart';
import '../../utils/translate_category.dart';
import '../../utils/category_icons.dart';

class OperationsListScreen extends StatefulWidget {
  final bool showBackButton;
  const OperationsListScreen({super.key, this.showBackButton = true});

  @override
  State<OperationsListScreen> createState() => _OperationsListScreenState();
}

class _OperationsListScreenState extends State<OperationsListScreen> {
  String? _advTypeFilter;
  DateTime? _advDateFrom;
  DateTime? _advDateTo;
  String _advAmountFrom = '';
  String _advAmountTo = '';
  String _advComment = '';
  String? _advTagName;
  int? _advTagId;
  List<String> _advAccountIds = [];
  List<int> _advProjectIds = [];
  List<int> _advContractorIds = [];
  final Map<int, String> _advProjectNames = {};
  final Map<int, String> _advContractorNames = {};
  List<String> _advCategoryIds = [];
  bool _sortByInputTime = false;
  bool _sortByUpdated = false;
  String? _reportCategoryId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map<String, dynamic>) {
      if (args['sort'] == 'date_desc') { _sortByInputTime = false; _sortByUpdated = false; }
      if (_reportCategoryId == null) {
        setState(() {
          _reportCategoryId = args['categoryId'] as String?;
          final tagName = args['tagName'] as String?;
          if (tagName != null) _advTagName = tagName;
          final tagId = args['tagId'];
          if (tagId is int) _advTagId = tagId;
          if (tagId is String) _advTagId = int.tryParse(tagId);
          final dateFrom = args['dateFrom'] as String?;
          final dateTo = args['dateTo'] as String?;
          if (dateFrom != null) _advDateFrom = DateTime.tryParse(dateFrom);
          if (dateTo != null) _advDateTo = DateTime.tryParse(dateTo);
        });
      }
    }
    if (_advTagName == null && _advTagId != null) {
      final store = context.read<FinanceStore>();
      final tag = store.tags.where((t) => t.id == _advTagId.toString()).firstOrNull;
      if (tag != null) _advTagName = tag.name;
    }
  }

  bool get _hasAdvFilter =>
      _advTypeFilter != null ||
      _advDateFrom != null ||
      _advDateTo != null ||
      _advAmountFrom.isNotEmpty ||
      _advAmountTo.isNotEmpty ||
      _advComment.isNotEmpty ||
      _advTagName != null ||
      _advAccountIds.isNotEmpty ||
      _advCategoryIds.isNotEmpty ||
      _advProjectIds.isNotEmpty ||
      _advContractorIds.isNotEmpty;

  void _resetAdvFilter() {
    setState(() {
      _advTypeFilter = null;
      _advDateFrom = null;
      _advDateTo = null;
      _advAmountFrom = '';
      _advAmountTo = '';
      _advComment = '';
      _advTagName = null;
      _advTagId = null;
      _advAccountIds = [];
      _advCategoryIds = [];
      _advProjectIds = [];
      _advContractorIds = [];
      _advProjectNames.clear();
      _advContractorNames.clear();
    });
  }

  List<Operation>? _memoSource;
  String? _memoKey;
  List<Operation> _memoOps = const [];

  String get _filterKey => [
        _advTypeFilter,
        _advDateFrom?.toIso8601String(),
        _advDateTo?.toIso8601String(),
        _advAmountFrom,
        _advAmountTo,
        _advComment,
        _advTagName,
        _advAccountIds.join(','),
        _advProjectIds.join(','),
        _advContractorIds.join(','),
        _reportCategoryId,
        _sortByInputTime,
        _sortByUpdated,
      ].join('|');

  List<Operation> _opsFor(FinanceStore store) {
    final key = _filterKey;
    if (identical(store.operations, _memoSource) && key == _memoKey) return _memoOps;

    var ops = store.operations.where((o) => !o.isDeleted).toList();

    if (_advTypeFilter != null) {
      ops = ops.where((o) => o.type == _advTypeFilter).toList();
    }
    if (_reportCategoryId != null) {
      ops = ops.where((o) => o.categoryId == _reportCategoryId).toList();
    }
    if (_advCategoryIds.isNotEmpty) {
      ops = ops.where((o) => o.categoryId != null && _advCategoryIds.contains(o.categoryId)).toList();
    }
    if (_advAccountIds.isNotEmpty) {
      ops = ops.where((o) => _advAccountIds.contains(o.accountId) || (o.toAccountId != null && _advAccountIds.contains(o.toAccountId))).toList();
    }

    if (_advDateFrom != null) {
      ops = ops.where((o) {
        final d = DateTime.tryParse(o.date);
        return d != null && !d.isBefore(_advDateFrom!);
      }).toList();
    }
    if (_advDateTo != null) {
      final to = DateTime(_advDateTo!.year, _advDateTo!.month, _advDateTo!.day, 23, 59, 59);
      ops = ops.where((o) {
        final d = DateTime.tryParse(o.date);
        return d != null && !d.isAfter(to);
      }).toList();
    }
    if (_advAmountFrom.isNotEmpty) {
      final min = double.tryParse(_advAmountFrom.replaceAll(',', '.')) ?? 0;
      ops = ops.where((o) => o.amount >= min).toList();
    }
    if (_advAmountTo.isNotEmpty) {
      final max = double.tryParse(_advAmountTo.replaceAll(',', '.')) ?? double.infinity;
      ops = ops.where((o) => o.amount <= max).toList();
    }
    if (_advComment.isNotEmpty) {
      final q = _advComment.toLowerCase();
      ops = ops.where((o) {
        if ((o.comment ?? '').toLowerCase().contains(q)) return true;
        if (store.getTagsForOperation(o).any((t) => t.toLowerCase().contains(q))) return true;
        return false;
      }).toList();
    }
    if (_advTagName != null) {
      ops = ops.where((o) => store.getTagsForOperation(o).contains(_advTagName)).toList();
    }
    if (_advProjectIds.isNotEmpty) {
      ops = ops.where((o) => o.dimensions?.projectId != null && _advProjectIds.contains(o.dimensions!.projectId)).toList();
    }
    if (_advContractorIds.isNotEmpty) {
      ops = ops.where((o) => o.dimensions?.contractorId != null && _advContractorIds.contains(o.dimensions!.contractorId)).toList();
    }

    int byDateDesc(Operation a, Operation b) {
      final c = b.date.compareTo(a.date);
      if (c != 0) return c;
      // same timestamp: prefer most recently updated/created
      final c2 = (b.updatedAt ?? '').compareTo(a.updatedAt ?? '');
      if (c2 != 0) return c2;
      return (b.clientId ?? b.id).compareTo(a.clientId ?? a.id);
    }
    if (_sortByUpdated) {
      ops.sort((a, b) {
        final c = (b.updatedAt ?? b.date).compareTo(a.updatedAt ?? a.date);
        if (c != 0) return c;
        return byDateDesc(a, b);
      });
    } else if (_sortByInputTime) {
      ops.sort((a, b) {
        final c = (b.clientId ?? '').compareTo(a.clientId ?? '');
        if (c != 0) return c;
        return byDateDesc(a, b);
      });
    } else {
      ops.sort(byDateDesc);
    }

    _memoSource = store.operations;
    _memoKey = key;
    _memoOps = ops;
    return ops;
  }

  @override
  Widget build(BuildContext context) {
    final businessMode = context.watch<BusinessMode>().enabled;
    return Consumer<FinanceStore>(
      builder: (context, store, _) {
        final ops = _opsFor(store);

        final grouped = groupByDay(ops);
        final items = <dynamic>[
          for (final entry in grouped) ...[
            _DayHeader(formatDayLabel(entry.key, context)),
            for (final op in entry.value) _OpItem(op),
          ],
        ];

        return Stack(
          children: [
            ScreenScaffold(
              scrollable: false,
              title: context.tr('operations.title'),
              showBackButton: widget.showBackButton,
              actions: [
                IconButton(
                  icon: _hasAdvFilter
                      ? Icon(Icons.search, color: AppColors.primary, size: 22)
                      : Icon(Icons.search, color: AppColors.textSecondaryFor(context), size: 22),
                  onPressed: () => _showAdvFilterSheet(context, store),
                  tooltip: context.tr('filters.advanced_filter'),
                ),
              ],
              child: RefreshIndicator(
                onRefresh: () => store.fetchAllData(),
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.only(top: 16, left: 16, right: 16),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            businessMode
                                ? ScreenHint(
                                    hintId: 'business_operations',
                                    text: context.tr('business.hint.operations'))
                                : ScreenHint(
                                    hintId: 'operations',
                                    text: context.tr('hints.operations')),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                ChoiceChip(
                                  label: Text(context.tr('operations.sort_date')),
                                  selected: !_sortByUpdated,
                                  onSelected: (_) => setState(() => _sortByUpdated = false),
                                  selectedColor: AppColors.primary.withValues(alpha: 0.15),
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  label: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.update, size: 16, color: _sortByUpdated ? AppColors.primary : AppColors.textSecondaryFor(context)),
                                      const SizedBox(width: 4),
                                      Text(context.tr('operations.sort_updated')),
                                    ],
                                  ),
                                  selected: _sortByUpdated,
                                  onSelected: (_) => setState(() => _sortByUpdated = true),
                                  selectedColor: AppColors.primary.withValues(alpha: 0.15),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const SizedBox(height: 12),
                            if (_hasAdvFilter || _reportCategoryId != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        ops.isEmpty
                                            ? context.tr('filters.no_results')
                                            : context.tr('filters.count', namedArgs: {'count': ops.length.toString()}),
                                        style: TextStyle(fontSize: 14, color: ops.isEmpty ? AppColors.warning : AppColors.textSecondaryFor(context)),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => setState(() {
                                        _resetAdvFilter();
                                        _reportCategoryId = null;
                                        _sortByInputTime = false;
                                        _sortByUpdated = false;
                                      }),
                                      child: Text(context.tr('filters.reset'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary)),
                                    ),
                                  ],
                                ),
                              ),
                            if (_hasAdvFilter && ops.isEmpty && !store.allOperationsLoaded)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed: store.loadingAllOps ? null : () => store.loadAllOperations(),
                                  child: Text(context.tr('operations.load_all')),
                                ),
                              ),
                            if (!store.allOperationsLoaded && !_hasAdvFilter && _reportCategoryId == null)
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.info_outline, size: 16, color: AppColors.primary),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        context.tr('operations.load_all_hint'),
                                        style: Theme.of(context).textTheme.bodySmall!.copyWith(color: AppColors.textFor(context)),
                                      ),
                                    ),
                                    if (store.loadingAllOps)
                                      const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                    else
                                      TextButton(
                                        onPressed: () => store.loadAllOperations(),
                                        child: Text(context.tr('operations.load_all')),
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (ops.isEmpty && !_hasAdvFilter && _reportCategoryId == null)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: Padding(padding: const EdgeInsets.all(40), child: Text(context.tr('operations.empty'), style: TextStyle(color: AppColors.textSecondaryFor(context))))),
                      )
                    else ...[
                      if (_sortByInputTime || _sortByUpdated)
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          sliver: SliverList.builder(
                            itemCount: ops.length,
                            itemBuilder: (context, i) {
                              final op = ops[i];
                              final cat = store.getCategory(op.categoryId);
                              final acc = store.getAccount(op.accountId);
                              final toAcc = store.getAccount(op.toAccountId);
                              final IconData iconData;
                              final Color iconColor;
                              if (op.type == 'transfer') {
                                iconData = Icons.swap_horiz;
                                iconColor = AppColors.transfer;
                              } else {
                                iconData = cat != null ? categoryIconFor(cat, allCategories: store.categories) : (op.type == 'income' ? Icons.trending_up : Icons.trending_down);
                                iconColor = op.type == 'income' ? AppColors.income : AppColors.expense;
                              }
                              final title = op.type == 'transfer'
                                  ? '${acc?.name ?? ''} → ${toAcc?.name ?? ''}'
                                  : tCat(context, cat?.name ?? context.tr('operations.no_category'));
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: OperationListItem(
                                  key: ValueKey(op.id),
                                  title: title,
                                  subtitle: op.comment ?? acc?.name ?? '',
                                  tags: store.getTagsForOperation(op),
                                  formattedAmount: store.fmtOps(op.amount, fromCurrency: acc?.currency ?? 'RUB', date: op.date),
                                  type: op.type,
                                  icon: iconData,
                                  iconColor: iconColor,
                                  onTap: () => Navigator.pushNamed(context, '/operation-detail', arguments: {'operationId': op.id}),
                                  isPending: op.isPending,
                                ),
                              );
                            },
                          ),
                        )
                      else
                        SliverList.builder(
                          itemCount: items.length,
                          itemBuilder: (context, i) {
                            final item = items[i];
                            if (item is _DayHeader) {
                              return Padding(
                                padding: const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 4),
                                child: Text(item.label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                              );
                            }
                            final op = (item as _OpItem).op;
                            final cat = store.getCategory(op.categoryId);
                            final acc = store.getAccount(op.accountId);
                            final toAcc = store.getAccount(op.toAccountId);
                            final IconData iconData;
                            final Color iconColor;
                            if (op.type == 'transfer') {
                              iconData = Icons.swap_horiz;
                              iconColor = AppColors.transfer;
                            } else {
                              iconData = cat != null ? categoryIconFor(cat, allCategories: store.categories) : (op.type == 'income' ? Icons.trending_up : Icons.trending_down);
                              iconColor = op.type == 'income' ? AppColors.income : AppColors.expense;
                            }
                            final title = op.type == 'transfer'
                                ? '${acc?.name ?? ''} → ${toAcc?.name ?? ''}'
                                : tCat(context, cat?.name ?? context.tr('operations.no_category'));
                            return Container(
                              margin: const EdgeInsets.symmetric(horizontal: 12),
                              child: OperationListItem(
                                key: ValueKey(op.id),
                                title: title,
                                subtitle: op.comment ?? acc?.name ?? '',
                                tags: store.getTagsForOperation(op),
                                formattedAmount: store.fmtOps(op.amount, fromCurrency: acc?.currency ?? 'RUB', date: op.date),
                                type: op.type,
                                icon: iconData,
                                iconColor: iconColor,
                                onTap: () => Navigator.pushNamed(context, '/operation-detail', arguments: {'operationId': op.id}),
                                isPending: op.isPending,
                              ),
                            );
                          },
                        ),
                    ],
                    const SliverToBoxAdapter(child: SizedBox(height: 80)),
                  ],
                ),
              ),
            ),
        ExpandableFab(
          actions: [
            FabAction(icon: Icons.remove_circle_outline, label: context.tr('quick_actions.expense'), color: AppColors.expense, onTap: () => Navigator.pushNamed(context, '/add-operation', arguments: {'type': 'expense'})),
            FabAction(icon: Icons.add_circle_outline, label: context.tr('quick_actions.income'), color: AppColors.success, onTap: () => Navigator.pushNamed(context, '/add-operation', arguments: {'type': 'income'})),
            FabAction(icon: Icons.swap_horiz, label: context.tr('quick_actions.transfer'), color: AppColors.transfer, onTap: () => Navigator.pushNamed(context, '/add-operation', arguments: {'type': 'transfer'})),
            FabAction(icon: Icons.document_scanner, label: context.tr('quick_actions.receipt'), color: AppColors.accent, onTap: () => Navigator.pushNamed(context, '/scan-receipt')),
          ],
        ),
      ],
    );
  },
);
  }

  Widget _dimensionFilterField(
    BuildContext context, {
    required String label,
    required IconData icon,
    required List<int> selectedIds,
    required DimensionType type,
    required void Function(void Function()) setSheetState,
  }) {
    final nameMap = type == DimensionType.project ? _advProjectNames : _advContractorNames;
    final isEmpty = selectedIds.isEmpty;
    final text = isEmpty
        ? context.tr('filters.all')
        : selectedIds.map((id) => nameMap[id] ?? '#$id').join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () => _showDimensionPicker(context, type, setSheetState),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.cardFor(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isEmpty ? AppColors.borderFor(context) : AppColors.primary),
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: isEmpty ? AppColors.textSecondaryFor(context) : AppColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: isEmpty ? AppColors.textSecondaryFor(context) : AppColors.textFor(context)),
                  ),
                ),
                Icon(Icons.unfold_more, size: 18, color: AppColors.textSecondaryFor(context)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showDimensionPicker(
    BuildContext context,
    DimensionType type,
    void Function(void Function()) setSheetState,
  ) async {
    List<Dimension> dims = const [];
    try {
      dims = await context.read<DimensionsRepository>().get(type: type);
    } catch (_) {
      if (!mounted) return;
    }
    if (!mounted || !context.mounted) return;
    final selectedIds = type == DimensionType.project ? _advProjectIds : _advContractorIds;
    final nameMap = type == DimensionType.project ? _advProjectNames : _advContractorNames;
    final searchCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPickerState) {
          final q = searchCtrl.text.toLowerCase();
          final filtered = q.isEmpty ? dims : dims.where((d) => d.name.toLowerCase().contains(q)).toList();
          return DraggableScrollableSheet(
            initialChildSize: 0.7,
            minChildSize: 0.4,
            maxChildSize: 0.9,
            expand: false,
            builder: (ctx, scrollCtrl) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: TextField(
                    controller: searchCtrl,
                    decoration: InputDecoration(
                      hintText: context.tr('common.search'),
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    onChanged: (_) => setPickerState(() {}),
                  ),
                ),
                if (filtered.isEmpty)
                  Expanded(
                    child: Center(
                      child: Text(
                        context.tr('common.not_found'),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondaryFor(context)),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.builder(
                      controller: scrollCtrl,
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final d = filtered[i];
                        final selected = selectedIds.contains(d.id);
                        return CheckboxListTile(
                          value: selected,
                          onChanged: (v) {
                            setPickerState(() {
                              if (v == true) {
                                selectedIds.add(d.id);
                                nameMap[d.id] = d.name;
                              } else {
                                selectedIds.remove(d.id);
                              }
                            });
                            setSheetState(() {});
                          },
                          title: Text(d.name, style: const TextStyle(fontSize: 15)),
                          activeColor: AppColors.primary,
                          controlAffinity: ListTileControlAffinity.leading,
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showCategoryPicker(BuildContext context, FinanceStore store, void Function(void Function()) setSheetState) async {
    final searchCtrl = TextEditingController();
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPickerState) {
          final q = searchCtrl.text.toLowerCase();
          final seenIds = <String>{};
          final seenKeys = <String>{};
          final cats = <dynamic>[
            for (final c in store.categories)
              if (seenIds.add(c.id.toString()) && seenKeys.add('${c.type}|${c.parentId ?? ''}|${tCat(context, c.name).toLowerCase().trim()}'))
                c
          ];
          final byId = {for (final c in cats) c.id: c};
          // Sort: type, then parent name, then parent before children, then name.
          cats.sort((a, b) {
            final ta = a.type.compareTo(b.type);
            if (ta != 0) return ta;
            String rootName(dynamic c) {
              final pid = c.parentId as String?;
              if (pid == null || pid.isEmpty || pid == '0') return tCat(context, c.name as String).toLowerCase();
              final p = byId[pid];
              return p != null ? tCat(context, p.name).toLowerCase() : tCat(context, c.name as String).toLowerCase();
            }
            final ra = rootName(a);
            final rb = rootName(b);
            final rr = ra.compareTo(rb);
            if (rr != 0) return rr;
            final aIsParent = a.parentId == null || a.parentId!.isEmpty || a.parentId == '0';
            final bIsParent = b.parentId == null || b.parentId!.isEmpty || b.parentId == '0';
            if (aIsParent != bIsParent) return aIsParent ? -1 : 1;
            return tCat(context, a.name).toLowerCase().compareTo(tCat(context, b.name).toLowerCase());
          });
          final filtered = q.isEmpty
              ? cats
              : cats.where((c) {
                  final name = tCat(context, c.name).toLowerCase();
                  if (name.contains(q)) return true;
                  final pid = c.parentId;
                  if (pid != null && byId[pid] != null) {
                    return tCat(context, byId[pid]!.name).toLowerCase().contains(q);
                  }
                  return false;
                }).toList();

          final items = <dynamic>[];
          String? lastType;
          String? lastParent;
          for (final c in filtered) {
            final typeLabel = c.type == 'income' ? context.tr('operations.type_income') : context.tr('operations.type_expense');
            if (typeLabel != lastType) {
              items.add({'header': typeLabel});
              lastType = typeLabel;
              lastParent = null;
            }
            final pid = c.parentId;
            final parent = (pid != null && pid.isNotEmpty && pid != '0') ? byId[pid] : null;
            final isChild = parent != null;
            if (isChild) {
              final parentName = tCat(context, parent.name);
              if (parentName != lastParent) {
                items.add({'sub': parentName});
                lastParent = parentName;
              }
            } else {
              lastParent = null;
            }
            items.add(c);
          }

          return DraggableScrollableSheet(
            initialChildSize: 0.75,
            minChildSize: 0.4,
            maxChildSize: 0.95,
            expand: false,
            builder: (ctx, scrollCtrl) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: TextField(
                    controller: searchCtrl,
                    decoration: InputDecoration(
                      hintText: context.tr('common.search'),
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    onChanged: (_) => setPickerState(() {}),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final it = items[i];
                      if (it is Map && it['header'] != null) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: Text(it['header'] as String, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w800, color: AppColors.textSecondaryFor(context))),
                        );
                      }
                      if (it is Map && it['sub'] != null) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                          child: Text(it['sub'] as String, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700, color: AppColors.primary)),
                        );
                      }
                      final c = it;
                      final selected = _advCategoryIds.contains(c.id);
                      final isChild = c.parentId != null && c.parentId!.isNotEmpty && c.parentId != '0';
                      return CheckboxListTile(
                        value: selected,
                        onChanged: (v) {
                          setPickerState(() {
                            if (v == true) {
                              _advCategoryIds = [..._advCategoryIds, c.id];
                            } else {
                              _advCategoryIds = _advCategoryIds.where((id) => id != c.id).toList();
                            }
                          });
                          setSheetState(() {});
                          setState(() {});
                        },
                        contentPadding: EdgeInsets.only(left: isChild ? 32 : 8, right: 8),
                        title: Text(tCat(context, c.name), style: TextStyle(fontSize: 15, fontWeight: isChild ? FontWeight.w400 : FontWeight.w600)),
                        secondary: Icon(categoryIconFor(c, allCategories: store.categories), color: c.type == 'income' ? AppColors.income : AppColors.expense, size: 20),
                        controlAffinity: ListTileControlAffinity.leading,
                        dense: true,
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      searchCtrl.dispose();
    });
  }

  Future<void> _showAccountPicker(BuildContext context, FinanceStore store, void Function(void Function()) setSheetState) async {
    final searchCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPickerState) {
          final q = searchCtrl.text.toLowerCase();
          final filtered = q.isEmpty
              ? store.accounts
              : store.accounts.where((a) => a.name.toLowerCase().contains(q)).toList();
          return DraggableScrollableSheet(
            initialChildSize: 0.7,
            minChildSize: 0.4,
            maxChildSize: 0.9,
            expand: false,
            builder: (ctx, scrollCtrl) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: TextField(
                    controller: searchCtrl,
                    decoration: InputDecoration(
                      hintText: context.tr('common.search'),
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    onChanged: (_) => setPickerState(() {}),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final a = filtered[i];
                      final selected = _advAccountIds.contains(a.id);
                      return CheckboxListTile(
                        value: selected,
                        onChanged: (v) {
                          setPickerState(() {
                            if (v == true) {
                              _advAccountIds = [..._advAccountIds, a.id];
                            } else {
                              _advAccountIds = _advAccountIds.where((id) => id != a.id).toList();
                            }
                          });
                          setSheetState(() {});
                        },
                        secondary: Icon(_accountIcon(a.icon), color: parseColor(a.color)),
                        title: Text(a.name, style: const TextStyle(fontSize: 15)),
                        activeColor: AppColors.primary,
                        controlAffinity: ListTileControlAffinity.leading,
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Выбор метки: обычные теги, проекты и контрагенты в одном списке.
  /// Разрезы — те же метки, просто с дополнительной записью в `group_tags`.
  Future<void> _showTagPicker(
    BuildContext context,
    List<String> tags,
    void Function(void Function()) setSheetState,
  ) async {
    final repo = context.read<DimensionsRepository>();
    final projectNames = <String>{};
    final contractorNames = <String>{};
    try {
      for (final d in await repo.get(type: DimensionType.project)) {
        projectNames.add(d.name);
      }
      for (final d in await repo.get(type: DimensionType.contractor)) {
        contractorNames.add(d.name);
      }
    } catch (_) {
      // Справочники могут быть недоступны — тогда просто показываем все теги.
    }
    if (!mounted || !context.mounted) return;

    final searchCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPickerState) {
          final q = searchCtrl.text.toLowerCase();
          final filtered = q.isEmpty ? tags : tags.where((t) => t.toLowerCase().contains(q)).toList();
          final groups = <({String title, List<String> items})>[
            (title: context.tr('filters.tags_projects'),
             items: filtered.where(projectNames.contains).toList()),
            (title: context.tr('filters.tags_contractors'),
             items: filtered.where(contractorNames.contains).toList()),
            (title: context.tr('filters.tag'),
             items: filtered.where((t) => !projectNames.contains(t) && !contractorNames.contains(t)).toList()),
          ];

          Widget tile(String t) => ListTile(
                leading: Icon(Icons.label,
                    color: _advTagName == t ? AppColors.primary : AppColors.textSecondaryFor(context)),
                title: Text(t,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: _advTagName == t ? FontWeight.w600 : FontWeight.w400)),
                trailing: _advTagName == t ? Icon(Icons.check, color: AppColors.primary) : null,
                onTap: () {
                  setPickerState(() => _advTagName = _advTagName == t ? null : t);
                  setSheetState(() {});
                  Navigator.pop(ctx);
                },
              );

          return DraggableScrollableSheet(
            initialChildSize: 0.6,
            minChildSize: 0.3,
            maxChildSize: 0.9,
            expand: false,
            builder: (ctx, scrollCtrl) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: TextField(
                    controller: searchCtrl,
                    decoration: InputDecoration(
                      hintText: context.tr('common.search'),
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    onChanged: (_) => setPickerState(() {}),
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: scrollCtrl,
                    children: [
                      ListTile(
                        leading: Icon(Icons.clear, color: AppColors.danger),
                        title: Text(context.tr('filters.all_tags'), style: const TextStyle(fontSize: 15)),
                        onTap: () {
                          setPickerState(() => _advTagName = null);
                          setSheetState(() {});
                          Navigator.pop(ctx);
                        },
                      ),
                      for (final group in groups)
                        if (group.items.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                            child: Text(group.title,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textSecondaryFor(context))),
                          ),
                          for (final t in group.items) tile(t),
                        ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showAdvFilterSheet(BuildContext context, FinanceStore store) {
    final amountFromCtrl = TextEditingController(text: _advAmountFrom);
    final amountToCtrl = TextEditingController(text: _advAmountTo);
    final commentCtrl = TextEditingController(text: _advComment);
    List<String>? tagCache;
    int tagCacheOps = -1;
    if (!store.allOperationsLoaded) store.loadAllOperations();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: StatefulBuilder(
          builder: (ctx, setSheetState) {
            return DraggableScrollableSheet(
              initialChildSize: 0.85,
              minChildSize: 0.5,
              maxChildSize: 0.95,
              expand: false,
              builder: (ctx, scrollCtrl) {
                if (tagCache == null || tagCacheOps != store.operations.length) {
                  final tagSet = <String>{};
                  for (final op in store.operations) {
                    for (final t in store.getTagsForOperation(op)) {
                      tagSet.add(t);
                    }
                  }
                  tagCache = tagSet.toList()..sort();
                  tagCacheOps = store.operations.length;
                }
                final tags = tagCache!;

                return ListenableBuilder(
                  listenable: store,
                  builder: (ctx, _) => Padding(
                  padding: const EdgeInsets.all(20),
                  child: ListView(
                    controller: scrollCtrl,
                    children: [
                      if (store.loadingAllOps) ...[
                        const LinearProgressIndicator(),
                        const SizedBox(height: 12),
                      ],
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(context.tr('filters.advanced_filter'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
                          TextButton(
                            onPressed: () {
                              amountFromCtrl.clear();
                              amountToCtrl.clear();
                              commentCtrl.clear();
                              setSheetState(() {});
                              setState(() => _resetAdvFilter());
                            },
                            child: Text(context.tr('filters.reset'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.danger)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      Text(context.tr('filters.type'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(label: Text(context.tr('filters.all_types')), selected: _advTypeFilter == null, onSelected: (_) => setSheetState(() => _advTypeFilter = null), selectedColor: AppColors.primary.withValues(alpha: 0.15)),
                          ChoiceChip(label: Text(context.tr('filters.income')), selected: _advTypeFilter == 'income', onSelected: (_) => setSheetState(() => _advTypeFilter = _advTypeFilter == 'income' ? null : 'income'), selectedColor: AppColors.primary.withValues(alpha: 0.15)),
                          ChoiceChip(label: Text(context.tr('filters.expense')), selected: _advTypeFilter == 'expense', onSelected: (_) => setSheetState(() => _advTypeFilter = _advTypeFilter == 'expense' ? null : 'expense'), selectedColor: AppColors.primary.withValues(alpha: 0.15)),
                          ChoiceChip(label: Text(context.tr('filters.transfer')), selected: _advTypeFilter == 'transfer', onSelected: (_) => setSheetState(() => _advTypeFilter = _advTypeFilter == 'transfer' ? null : 'transfer'), selectedColor: AppColors.primary.withValues(alpha: 0.15)),
                        ],
                      ),
                      const SizedBox(height: 20),

                      Text(context.tr('operations.category'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () => _showCategoryPicker(context, store, setSheetState),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            color: AppColors.cardFor(context),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _advCategoryIds.isEmpty ? AppColors.borderFor(context) : AppColors.primary),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.category_outlined, size: 18, color: _advCategoryIds.isEmpty ? AppColors.textSecondaryFor(context) : AppColors.primary),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _advCategoryIds.isEmpty
                                      ? context.tr('filters.all_categories')
                                      : _advCategoryIds.map((id) => store.categories.where((c) => c.id == id).firstOrNull?.name ?? id).join(', '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: _advCategoryIds.isEmpty ? AppColors.textSecondaryFor(context) : AppColors.textFor(context)),
                                ),
                              ),
                              Icon(Icons.unfold_more, size: 18, color: AppColors.textSecondaryFor(context)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (store.accounts.length > 1) ...[
                        Text(context.tr('filters.account'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () => _showAccountPicker(context, store, setSheetState),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              color: AppColors.cardFor(context),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _advAccountIds.isEmpty ? AppColors.borderFor(context) : AppColors.primary),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.account_balance_wallet, size: 18, color: _advAccountIds.isEmpty ? AppColors.textSecondaryFor(context) : AppColors.primary),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _advAccountIds.isEmpty
                                        ? context.tr('filters.all_accounts')
                                        : _advAccountIds.map((id) => store.accounts.where((a) => a.id == id).firstOrNull?.name ?? id).join(', '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: _advAccountIds.isEmpty ? AppColors.textSecondaryFor(context) : AppColors.textFor(context)),
                                  ),
                                ),
                                Icon(Icons.unfold_more, size: 18, color: AppColors.textSecondaryFor(context)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],


                      _dimensionFilterField(
                        context,
                        label: '${context.tr('business.dimension.project')} (${kDimensionGroupsByType[DimensionType.project]!.map((g) => context.tr(g.labelKey)).join(', ')})',
                        icon: Icons.folder_outlined,
                        selectedIds: _advProjectIds,
                        type: DimensionType.project,
                        setSheetState: setSheetState,
                      ),
                      const SizedBox(height: 20),
                      _dimensionFilterField(
                        context,
                        label: '${context.tr('business.dimension.contractor')} (${kDimensionGroupsByType[DimensionType.contractor]!.map((g) => context.tr(g.labelKey)).join(', ')})',
                        icon: Icons.people_outline,
                        selectedIds: _advContractorIds,
                        type: DimensionType.contractor,
                        setSheetState: setSheetState,
                      ),
                      const SizedBox(height: 20),

                      Text(context.tr('filters.period'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _dateTile(context, context.tr('filters.from_date'), _advDateFrom, (d) => setSheetState(() => _advDateFrom = d)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _dateTile(context, context.tr('filters.to_date'), _advDateTo, (d) => setSheetState(() => _advDateTo = d)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      Text(context.tr('filters.amount'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: amountFromCtrl,
                              decoration: InputDecoration(labelText: context.tr('filters.from_amount'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), isDense: true),
                              keyboardType: TextInputType.number,
                              onChanged: (v) => _advAmountFrom = v,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: amountToCtrl,
                              decoration: InputDecoration(labelText: context.tr('filters.to_amount'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), isDense: true),
                              keyboardType: TextInputType.number,
                              onChanged: (v) => _advAmountTo = v,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      Text(context.tr('filters.comment'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
                      const SizedBox(height: 8),
                      TextField(
                        controller: commentCtrl,
                        decoration: InputDecoration(hintText: context.tr('filters.comment_hint'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), isDense: true, prefixIcon: const Icon(Icons.search, size: 20)),
                        onChanged: (v) => _advComment = v,
                      ),

                      const SizedBox(height: 20),
                      Text(context.tr('filters.tag'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () => _showTagPicker(context, tags, setSheetState),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            color: AppColors.cardFor(context),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _advTagName == null ? AppColors.borderFor(context) : AppColors.primary),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.label_outline, size: 18, color: _advTagName == null ? AppColors.textSecondaryFor(context) : AppColors.primary),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _advTagName ?? context.tr('filters.all_tags'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: _advTagName == null ? AppColors.textSecondaryFor(context) : AppColors.textFor(context)),
                                ),
                              ),
                              Icon(Icons.unfold_more, size: 18, color: AppColors.textSecondaryFor(context)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () {
                            setState(() {});
                            Navigator.pop(ctx);
                          },
                          child: Text(context.tr('filters.apply'), style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
                );
              },
            );
          },
        ),
        );
      },
    ).whenComplete(() {
      Future<void>.delayed(const Duration(milliseconds: 400), () {
        amountFromCtrl.dispose();
        amountToCtrl.dispose();
        commentCtrl.dispose();
      });
    });
  }

  Widget _dateTile(BuildContext context, String label, DateTime? value, ValueChanged<DateTime?> onChanged) {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: value ?? DateTime.now(),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          onChanged(value != null && picked == value ? null : picked);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today, size: 16, color: value != null ? AppColors.primary : AppColors.textSecondaryFor(context)),
            const SizedBox(width: 8),
            Expanded(
              child:               Text(
                value != null ? formatDate(value.toIso8601String().substring(0, 10)) : label,
                style: TextStyle(fontSize: 14, color: value != null ? AppColors.textFor(context) : AppColors.textSecondaryFor(context)),
              ),
            ),
            if (value != null)
              GestureDetector(
                onTap: () => onChanged(null),
                child: Icon(Icons.close, size: 14, color: AppColors.textSecondaryFor(context)),
              ),
          ],
        ),
      ),
    );
  }

  IconData _accountIcon(String icon) {
    const map = {'cash': Icons.money, 'credit_card': Icons.credit_card, 'savings': Icons.savings, 'account_balance': Icons.account_balance, 'wallet': Icons.account_balance_wallet, 'payments': Icons.payments, 'currency_ruble': Icons.currency_ruble, 'card_giftcard': Icons.card_giftcard};
    return map[icon] ?? Icons.account_balance_wallet;
  }
}

class _DayHeader {
  final String label;
  const _DayHeader(this.label);
}

class _OpItem {
  final dynamic op;
  const _OpItem(this.op);
}
