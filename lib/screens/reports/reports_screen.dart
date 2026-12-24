import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../components/common/app_card.dart';
import '../../components/common/screen_hint.dart';
import '../../components/common/screen_scaffold.dart';
import '../../components/common/simple_bar_chart.dart';
import '../../components/common/simple_pie_chart.dart';
import '../../business/business_mode.dart';
import '../../business/business_reports_screen.dart';
import '../../components/charts/monthly_trend_chart.dart';
import '../../services/currency_rate_service.dart';
import '../../store/finance_store.dart';
import '../../theme/theme.dart';
import '../../utils/format.dart';
import '../../utils/translate_category.dart';

class ReportsScreen extends StatefulWidget {
  final bool showBackButton;
  const ReportsScreen({super.key, this.showBackButton = true});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late DateTime _selectedMonth;
  DateTime? _customFrom;
  DateTime? _customTo;
  String _chartType = 'pie';
  String _incomeChartType = 'pie';
  String? _preset;

  bool _needsFullHistory() {
    final from3m = DateTime(DateTime.now().year, DateTime.now().month - 2, 1);
    if (_isCustomPeriod && _customFrom != null && _customFrom!.isBefore(from3m)) return true;
    if (!_isCustomPeriod && _selectedMonth.isBefore(from3m)) return true;
    return false;
  }

  @override
  void initState() {
    super.initState();
    _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
  }

  void _prevMonth() => setState(() { _preset = null; _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1, 1); });
  void _nextMonth() => setState(() { _preset = null; _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1); });

  void _applyPreset(String preset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _preset = preset;
      switch (preset) {
        case 'week':
          _customFrom = today.subtract(const Duration(days: 6));
          _customTo = today;
        case '3months':
          _customFrom = DateTime(today.year, today.month - 2, 1);
          _customTo = today;
        case 'year':
          _customFrom = DateTime(today.year, 1, 1);
          _customTo = DateTime(today.year, 12, 31);
      }
    });
  }

  bool get _isCustomPeriod => _customFrom != null || _customTo != null;

  bool _inPeriod(op, store) {
    if (_isCustomPeriod) {
      final d = DateTime.tryParse(op.date);
      if (d == null) return false;
      if (_customFrom != null && d.isBefore(_customFrom!)) return false;
      if (_customTo != null) {
        final to = DateTime(_customTo!.year, _customTo!.month, _customTo!.day, 23, 59, 59);
        if (d.isAfter(to)) return false;
      }
      return true;
    }
    return store.isInMonth(op.date, _selectedMonth);
  }

  String _periodLabel() {
    if (_isCustomPeriod) {
      final from = _customFrom != null ? formatDate(_customFrom!.toIso8601String().substring(0, 10)) : '...';
      final to = _customTo != null ? formatDate(_customTo!.toIso8601String().substring(0, 10)) : '...';
      return '$from — $to';
    }
    final months = ['month.long.1', 'month.long.2', 'month.long.3', 'month.long.4', 'month.long.5', 'month.long.6', 'month.long.7', 'month.long.8', 'month.long.9', 'month.long.10', 'month.long.11', 'month.long.12'];
    return '${context.tr(months[_selectedMonth.month - 1])} ${_selectedMonth.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<FinanceStore>(
      builder: (context, store, _) {
        // Бизнес-режим: вместо личных пайчартов — разрезы и отчёты R1–R12.
        if (context.watch<BusinessMode>().enabled) {
          return BusinessReportsScreen(showBackButton: widget.showBackButton);
        }
        final needFull = _needsFullHistory() && !store.allOperationsLoaded;
        if (needFull && !store.loadingAllOps) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) store.loadAllOperations();
          });
        }
        final opsInMonth = store.operations.where((o) => _inPeriod(o, store) && !o.isDeleted).toList();
        double amtRub(o) {
          final acc = store.getAccount(o.accountId);
          final from = acc?.currency ?? o.currency;
          return CurrencyRateService.convert(o.amount, from, 'RUB', store.rates);
        }
        final monthIncome = opsInMonth.where((o) => o.type == 'income').fold<double>(0, (s, o) => s + amtRub(o));
        final monthExpense = opsInMonth.where((o) => o.type == 'expense').fold<double>(0, (s, o) => s + amtRub(o));
        final catAmounts = <String, double>{};
        final incomeCatAmounts = <String, double>{};
        for (final o in opsInMonth) {
          final amt = amtRub(o);
          if (o.type == 'expense' && o.categoryId != null) {
            catAmounts[o.categoryId!] = (catAmounts[o.categoryId!] ?? 0) + amt;
          } else if (o.type == 'income' && o.categoryId != null) {
            incomeCatAmounts[o.categoryId!] = (incomeCatAmounts[o.categoryId!] ?? 0) + amt;
          }
        }

        final catTotals = store.categories
            .where((c) => c.type == 'expense' && (catAmounts[c.id] ?? 0) > 0)
            .map((c) => (category: c, total: catAmounts[c.id]!))
            .toList()
          ..sort((a, b) => b.total.compareTo(a.total));

        final catExpense = catTotals.fold<double>(0, (s, e) => s + e.total);
        final otherTotal = catTotals.length > 6 ? catTotals.skip(6).fold<double>(0, (s, e) => s + e.total) : 0.0;
        final chartSlices = <({String label, double value, Color color})>[];
        final expenseSliceCats = <String?>[];
        for (int i = 0; i < catTotals.length && i < 6; i++) {
          chartSlices.add((label: tCat(context, catTotals[i].category.name), value: catTotals[i].total, color: _chartPalette[i % _chartPalette.length]));
          expenseSliceCats.add(catTotals[i].category.id);
        }
        if (otherTotal > 0) {
          chartSlices.add((label: context.tr('reports.other'), value: otherTotal, color: AppColors.textSecondaryFor(context)));
          expenseSliceCats.add(null);
        }

        final incomeCatTotals = store.categories
            .where((c) => c.type == 'income' && (incomeCatAmounts[c.id] ?? 0) > 0)
            .map((c) => (category: c, total: incomeCatAmounts[c.id]!))
            .toList()
          ..sort((a, b) => b.total.compareTo(a.total));

        final incomeCatTotal = incomeCatTotals.fold<double>(0, (s, e) => s + e.total);
        final incomeOtherTotal = incomeCatTotals.length > 6 ? incomeCatTotals.skip(6).fold<double>(0, (s, e) => s + e.total) : 0.0;
        final incomeChartSlices = <({String label, double value, Color color})>[];
        final incomeSliceCats = <String?>[];
        for (int i = 0; i < incomeCatTotals.length && i < 6; i++) {
          incomeChartSlices.add((label: tCat(context, incomeCatTotals[i].category.name), value: incomeCatTotals[i].total, color: _incomePalette[i % _incomePalette.length]));
          incomeSliceCats.add(incomeCatTotals[i].category.id);
        }
        if (incomeOtherTotal > 0) {
          incomeChartSlices.add((label: context.tr('reports.other'), value: incomeOtherTotal, color: AppColors.textSecondaryFor(context)));
          incomeSliceCats.add(null);
        }

        return ScreenScaffold(
          title: context.tr('reports.title'),
          showBackButton: widget.showBackButton,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ScreenHint(hintId: 'reports', text: context.tr('hints.reports')),
              if (store.loadingAllOps)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr('reports.loading_history'),
                          style: Theme.of(context).textTheme.bodySmall!.copyWith(color: AppColors.textFor(context)),
                        ),
                      ),
                    ],
                  ),
                ),
              Row(
                children: [
                  if (!_isCustomPeriod) IconButton(icon: const Icon(Icons.chevron_left), onPressed: _prevMonth, padding: EdgeInsets.zero, constraints: const BoxConstraints()),
                  Expanded(child: Text(_periodLabel(), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: AppColors.textFor(context)), textAlign: TextAlign.center)),
                  if (!_isCustomPeriod) IconButton(icon: const Icon(Icons.chevron_right), onPressed: _nextMonth, padding: EdgeInsets.zero, constraints: const BoxConstraints()),
                  TextButton.icon(
                    icon: Icon(_isCustomPeriod ? Icons.clear : Icons.date_range, size: 20, color: _isCustomPeriod ? AppColors.danger : AppColors.primary),
                    label: Text(_isCustomPeriod ? context.tr('reports.clear_period') : context.tr('reports.choose_period'), maxLines: 2, style: Theme.of(context).textTheme.bodySmall!.copyWith(color: _isCustomPeriod ? AppColors.danger : AppColors.primary)),
                    onPressed: _isCustomPeriod ? () => setState(() { _customFrom = null; _customTo = null; _preset = null; }) : _pickPeriod,
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _presetChip(context, '3months', context.tr('reports.preset.3months')),
                  _presetChip(context, 'year', context.tr('reports.preset.year')),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: AppCard(
                      child: Column(
                        children: [
                          Expanded(child: Text(context.tr('reports.income'), style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w600, color: AppColors.success))),
                          const SizedBox(height: 4),
                          Text(store.fmtReports(monthIncome), style: Theme.of(context).textTheme.bodyLarge!.copyWith(fontWeight: FontWeight.w700, color: AppColors.textFor(context))),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppCard(
                      child: Column(
                        children: [
                          Expanded(child: Text(context.tr('reports.expense'), style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w600, color: AppColors.expense))),
                          const SizedBox(height: 4),
                          Text(store.fmtReports(monthExpense), style: Theme.of(context).textTheme.bodyLarge!.copyWith(fontWeight: FontWeight.w700, color: AppColors.textFor(context))),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              MonthlyTrendChart(from: _customFrom, to: _customTo, anchorMonth: _selectedMonth),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: Text(context.tr('reports.expense'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: AppColors.textFor(context)))),
                  Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.pie_chart, color: _chartType == 'pie' ? AppColors.primary : AppColors.textSecondaryFor(context), size: 22),
                        onPressed: () => setState(() => _chartType = 'pie'),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: Icon(Icons.bar_chart, color: _chartType == 'bar' ? AppColors.primary : AppColors.textSecondaryFor(context), size: 22),
                        onPressed: () => setState(() => _chartType = 'bar'),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (catTotals.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text(context.tr('home.no_expenses'), style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: AppColors.textSecondaryFor(context)))),
                )
else ...[
                Center(
                    child: _chartType == 'bar'
                      ? SimpleBarChart(slices: chartSlices, height: 200, showPercentages: true, onBarTap: (i) => _openSliceOperations(expenseSliceCats, i))
                      : SimplePieChart(
                          slices: chartSlices,
                          size: 220,
                          holeRadius: 0.5,
                          showPercentages: true,
                          onSliceTap: (i) => _openSliceOperations(expenseSliceCats, i),
                        ),
                ),
                const SizedBox(height: 16),
                ..._buildCategoryRows(catTotals, catExpense, store, _chartPalette),
              ],
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: Text(context.tr('reports.income'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: AppColors.textFor(context)))),
                  Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.pie_chart, color: _incomeChartType == 'pie' ? AppColors.primary : AppColors.textSecondaryFor(context), size: 22),
                        onPressed: () => setState(() => _incomeChartType = 'pie'),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: Icon(Icons.bar_chart, color: _incomeChartType == 'bar' ? AppColors.primary : AppColors.textSecondaryFor(context), size: 22),
                        onPressed: () => setState(() => _incomeChartType = 'bar'),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (incomeCatTotals.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text(context.tr('reports.no_income'), style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: AppColors.textSecondaryFor(context)))),
                )
              else ...[
                Center(
                  child: _incomeChartType == 'bar'
                    ? SimpleBarChart(slices: incomeChartSlices, height: 200, showPercentages: true, onBarTap: (i) => _openSliceOperations(incomeSliceCats, i))
                    : SimplePieChart(
                        slices: incomeChartSlices,
                        size: 220,
                        holeRadius: 0.5,
                        showPercentages: true,
                        onSliceTap: (i) => _openSliceOperations(incomeSliceCats, i),
                      ),
                ),
                const SizedBox(height: 16),
                ..._buildCategoryRows(incomeCatTotals, incomeCatTotal, store, _incomePalette),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _presetChip(BuildContext context, String preset, String label) {
    final active = _preset == preset;
    return ChoiceChip(
      label: Text(label, style: Theme.of(context).textTheme.bodySmall!.copyWith(color: active ? Colors.white : AppColors.textFor(context))),
      selected: active,
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.backgroundFor(context),
      onSelected: (_) => _applyPreset(preset),
    );
  }

  void _pickPeriod() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: _customFrom != null && _customTo != null
          ? DateTimeRange(start: _customFrom!, end: _customTo!)
          : null,
    );
     if (picked != null) {
       setState(() {
         _customFrom = picked.start;
         _customTo = picked.end;
         _preset = null;
       });
     }
  }

  void _openSliceOperations(List<String?> sliceCats, int index) {
    if (index < 0 || index >= sliceCats.length) return;
    final args = <String, dynamic>{
      'dateFrom': _customFrom?.toIso8601String().substring(0, 10) ?? _selectedMonth.toIso8601String().substring(0, 10),
      'dateTo': _customTo?.toIso8601String().substring(0, 10) ?? DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).toIso8601String().substring(0, 10),
    };
    final catId = sliceCats[index];
    if (catId != null) args['categoryId'] = catId;
    Navigator.pushNamed(context, '/operations', arguments: args);
  }

  List<Widget> _buildCategoryRows(List<({dynamic category, double total})> catTotals, double monthExpense, FinanceStore store, List<Color> palette) {
    final top = catTotals.take(6).toList();
    final otherTotal = catTotals.length > 6 ? catTotals.skip(6).fold<double>(0, (s, e) => s + e.total) : 0.0;
    return [
      ...top.map((e) {
        final percent = monthExpense > 0 ? e.total / monthExpense * 100 : 0.0;
        final color = palette[top.indexOf(e) % palette.length];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GestureDetector(
            onTap: () {
              Navigator.pushNamed(context, '/operations',
                arguments: {
                  'categoryId': e.category.id,
                  'dateFrom': _customFrom?.toIso8601String().substring(0, 10) ?? _selectedMonth.toIso8601String().substring(0, 10),
                  'dateTo': _customTo?.toIso8601String().substring(0, 10) ?? DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).toIso8601String().substring(0, 10),
                },
              );
            },
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(tCat(context, e.category.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: AppColors.textFor(context)))),
                  const SizedBox(width: 8),
                  Text('${percent.round()}% · ${store.fmtReports(e.total)}', maxLines: 1, softWrap: false, style: TextStyle(fontSize: 14, color: AppColors.textSecondaryFor(context))),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Container(height: 6, color: AppColors.borderFor(context), child: FractionallySizedBox(widthFactor: percent / 100, child: Container(color: color))),
              ),
            ],
          ),
          ),
        );
      }),
      if (otherTotal > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(child: Text(context.tr('reports.other'), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: AppColors.textSecondaryFor(context)))),
              const SizedBox(width: 8),
              Text('${monthExpense > 0 ? (otherTotal / monthExpense * 100).round() : 0}% · ${store.fmtReports(otherTotal)}', maxLines: 1, softWrap: false, style: TextStyle(fontSize: 14, color: AppColors.textSecondaryFor(context))),
            ],
          ),
        ),
    ];
  }

  List<Color> get _chartPalette => AppColors.chartPalette;

  // Доходная диаграмма: первый цвет — наш зелёный, далее все цвета кроме красного и жёлтого.
  static final List<Color> _incomePalette = [
    AppColors.income,
    const Color(0xFF1E88E5),
    const Color(0xFF8E24AA),
    const Color(0xFF00ACC1),
    const Color(0xFF3949AB),
    const Color(0xFFD81B60),
    const Color(0xFF26A69A),
    const Color(0xFF5C6BC0),
    const Color(0xFFAB47BC),
    const Color(0xFF795548),
    const Color(0xFF00897B),
    const Color(0xFFFB8C00),
    const Color(0xFFF4511E),
    const Color(0xFFFF7043),
    const Color(0xFF7CB342),
    const Color(0xFFC0CA33),
    const Color(0xFF6D4C41),
  ];
}
