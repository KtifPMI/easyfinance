import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:provider/provider.dart';
import '../../components/common/app_card.dart';
import '../../components/common/simple_pie_chart.dart';
import '../../components/common/screen_hint.dart';
import '../../components/common/screen_scaffold.dart';
import '../../services/csv_export_service.dart';
import '../../theme/theme.dart';
import '../../utils/format.dart';
import 'data/dimensions_repository.dart';
import 'data/reports_api_repository.dart';
import 'models/dimension.dart';

/// Экран «Отчёты» бизнес-режима.
///
/// Все числа приходят с сервера (`dimensions.report`). В UI выводятся 7
/// отчётов под номерами 1–7: R1, R2, R3, R4, R8, R11, R12.
/// Остальные серверные типы в список не входят.
class BusinessReportsScreen extends StatefulWidget {
  final bool showBackButton;
  const BusinessReportsScreen({super.key, this.showBackButton = true});

  @override
  State<BusinessReportsScreen> createState() => _BusinessReportsScreenState();
}

class _BusinessReportsScreenState extends State<BusinessReportsScreen> {
  /// Серверные типы в том порядке, в котором их видит пользователь.
  static const _reports = <String>[
    'R1', 'R2', 'R3', 'R4', 'R8', 'R11', 'R12',
  ];

  /// Hints in the same order as [_reports].
  static const _hints = <String>[
    'business.report.hint1',
    'business.report.hint2',
    'business.report.hint3',
    'business.report.hint4',
    'business.report.hint8',
    'business.report.hint11',
    'business.report.hint12',
  ];

  late DateTime _selectedMonth;
  DateTime? _customFrom;
  DateTime? _customTo;
  String? _preset;
  DimensionGroup _selectedGroup = DimensionGroup.projects;

  DimensionType get _dimensionType => kDimensionGroupsByType[DimensionType.contractor]!.contains(_selectedGroup)
      ? DimensionType.contractor
      : DimensionType.project;
  String get _dimension => _dimensionType == DimensionType.project ? 'project' : 'contractor';
  String _type = 'R1';
  /// Для отчёта 10: конкретный проект (формат API — tag_id).
  List<Dimension> _projects = const <Dimension>[];
  int? _selectedProjectId;
  bool _loading = false;
  String? _error;
  BusinessReportResult? _result;

  double _taxRate = 6;
  bool _taxCustomRate = false;
  final TextEditingController _taxRateCtrl = TextEditingController(text: '6');
  String _taxBaseMode = 'profit'; // income | profit (по умолчанию считаем с прибыли)

  @override
  void initState() {
    super.initState();
    _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
    context.read<DimensionsRepository>().get(type: DimensionType.project).then((rows) {
      if (mounted) setState(() => _projects = rows);
    }).catchError((_) {});
    _load();
  }

  bool get _isCustomPeriod => _customFrom != null || _customTo != null;

  DateTime _from() {
    if (_isCustomPeriod && _customFrom != null) return _customFrom!;
    final now = DateTime.now();
    switch (_preset) {
      case '3m':
        return DateTime(now.year, now.month - 2, 1);
      case '6m':
        return DateTime(now.year, now.month - 5, 1);
      case 'year':
        if (_type == 'R12') return DateTime(_selectedMonth.year, 1, 1);
        if (_type == 'R3') return DateTime(_selectedMonth.year, 1, 1);
        return DateTime(now.year, 1, 1);
      case 'all':
        return DateTime(2000, 1, 1);
      default:
        return DateTime(_selectedMonth.year, _selectedMonth.month, 1);
    }
  }

  DateTime _to() {
    if (_isCustomPeriod && _customTo != null) return _customTo!;
    final now = DateTime.now();
    switch (_preset) {
      case '3m':
      case '6m':
      case 'year':
      case 'all':
        if ((_type == 'R3' || _type == 'R12') && _preset == 'year') {
          return DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0);
        }
        return DateTime(now.year, now.month, now.day);
      default:
        return DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0);
    }
  }

  String _periodLabel() {
    if (_isCustomPeriod) {
      final from = _customFrom != null ? formatDate(_customFrom!.toIso8601String().substring(0, 10)) : '...';
      final to = _customTo != null ? formatDate(_customTo!.toIso8601String().substring(0, 10)) : '...';
      return '$from — $to';
    }
    const months = ['month.long.1', 'month.long.2', 'month.long.3', 'month.long.4', 'month.long.5', 'month.long.6', 'month.long.7', 'month.long.8', 'month.long.9', 'month.long.10', 'month.long.11', 'month.long.12'];
    if (_preset == 'year' && _type == 'R3') {
      return '${context.tr(months[0])} – ${context.tr(months[_selectedMonth.month - 1])} ${_selectedMonth.year}';
    }
    return '${context.tr(months[_selectedMonth.month - 1])} ${_selectedMonth.year}';
  }

  void _prevMonth() {
    setState(() {
      _preset = null;
      _customFrom = null;
      _customTo = null;
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1, 1);
    });
    _load();
  }

  void _nextMonth() {
    setState(() {
      _preset = null;
      _customFrom = null;
      _customTo = null;
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1);
    });
    _load();
  }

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
          if (_type == 'R3') {
            _customFrom = DateTime(_selectedMonth.year, 1, 1);
            _customTo = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0);
          } else {
            _customFrom = DateTime(today.year, 1, 1);
            _customTo = DateTime(today.year, 12, 31);
          }
      }
    });
    _load();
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

  void _showGroupPicker(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
            const SizedBox(height: 8),
            Container(width: 36, height: 4, decoration: BoxDecoration(color: AppColors.borderFor(context), borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(context.tr('business.group_label'), style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Align(alignment: Alignment.centerLeft, child: Text(context.tr(DimensionType.project.labelKey), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondaryFor(context), fontWeight: FontWeight.w600))),
            ),
            for (final g in kDimensionGroupsByType[DimensionType.project]!)
              ListTile(
                title: Text(context.tr(g.labelKey)),
                trailing: _selectedGroup == g ? const Icon(Icons.check, color: AppColors.primary) : null,
                onTap: () {
                  Navigator.pop(ctx);
                  if (_selectedGroup == g) return;
                  setState(() {
                    _selectedGroup = g;
                    _selectedProjectId = null;
                    if (_isHidden(_type)) _type = 'R1';
                  });
                  _load();
                },
              ),
            const Divider(height: 8),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Align(alignment: Alignment.centerLeft, child: Text(context.tr('business.dimension.contractor'), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondaryFor(context), fontWeight: FontWeight.w600))),
            ),
            for (final g in kDimensionGroupsByType[DimensionType.contractor]!)
              ListTile(
                title: Text(context.tr(g.labelKey)),
                trailing: _selectedGroup == g ? const Icon(Icons.check, color: AppColors.primary) : null,
                onTap: () {
                  Navigator.pop(ctx);
                  if (_selectedGroup == g) return;
                  setState(() {
                    _selectedGroup = g;
                    _selectedProjectId = null;
                    if (_isHidden(_type)) _type = 'R1';
                  });
                  _load();
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    ),
  );
  }

  Future<void> _pickPeriod() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2015),
      lastDate: DateTime(DateTime.now().year + 2, 12, 31),
      initialDateRange: _customFrom != null && _customTo != null
          ? DateTimeRange(start: _customFrom!, end: _customTo!)
          : DateTimeRange(start: _from(), end: _to()),
      helpText: context.tr('business.report.custom'),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _customFrom = picked.start;
      _customTo = picked.end;
      _preset = null;
    });
    _load();
  }

  bool get _needsProjectSelection => _type == 'R10' && _selectedProjectId == null;

  Future<void> _load() async {
    if (_needsProjectSelection) {
      setState(() {
        _loading = false;
        _error = null;
        _result = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await context.read<ReportsApiRepository>().getReport(
            type: _type,
            dimension: _reportDimension(),
            group: _reportGroup(),
            from: _from(),
            to: _to(),
            tagIds: _reportTagIds(),
          );
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final msg = (e is ReportsException && e.code == 'offline')
          ? context.tr('reports.offline_hint')
          : context.tr('business.report.load_error');
      setState(() {
        _error = msg;
        _loading = false;
      });
    }
  }

  List<int>? _reportTagIds() {
    // R12 is account-wide: no drill-down by project/contractor.
    if (_type == 'R12') return null;
    return _type == 'R10' && _selectedProjectId != null ? <int>[_selectedProjectId!] : null;
  }

  String? _reportGroup() {
    // R12 is account-wide: omit group so the server does not filter by
    // projects / buyers / suppliers. Same data regardless of selected group.
    if (_type == 'R12') return null;
    if (_type == 'R10' && _selectedProjectId != null) {
      final p = _projects.where((d) => d.tagId == _selectedProjectId).firstOrNull;
      if (p != null) return p.group.name;
    }
    return _selectedGroup.name;
  }

  String _reportDimension() {
    // Dimension only affects tag metadata; with no group R12 includes all ops.
    if (_type == 'R12') return 'project';
    return _dimension;
  }

  Future<void> _export() async {
    if (_needsProjectSelection) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('business.report.select_project_hint'))),
      );
      return;
    }
    try {
      var from = _from();
      var to = _to();
      if (_type == 'R8' || _type == 'R12') {
        final now = DateTime.now();
        from = DateTime(now.year, 1, 1);
        to = DateTime(now.year, 12, 31);
      }
      final csv = await context.read<ReportsApiRepository>().getCsv(
            type: _type,
            dimension: _reportDimension(),
            group: _reportGroup(),
            from: from,
            to: to,
            tagIds: _reportTagIds(),
          );
      if (csv.trim().isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('business.report.empty'))),
        );
        return;
      }
      await CsvExportService.exportText(
        csv,
        'easyfinance_report_${_type}_${_dimension}_${_from().toIso8601String().substring(0, 10)}',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('business.report.csv_saved'))),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('business.report.csv_error'))),
      );
    }
  }

  static const _skipKeys = <String>{
    'id', 'title', 'subtype', 'group', 'tag_id', 'project_id', 'contractor_id',
    'dimension', 'dimension_id', 'drill_tag_ids', 'type', 'pending',
  };

  static String _label(String key) {
    switch (key) {
      case 'income':
        return 'business.report.income';
      case 'expense':
        return 'business.report.expense';
      case 'balance':
        return 'business.report.balance';
      case 'count':
        return 'business.report.count';
      case 'pending':
        return 'business.report.pending';
      case 'percent':
        return 'business.report.share';
      case 'month':
        return 'business.report.month';
      case 'prev_income':
        return 'business.report.prev_income';
      case 'prev_expense':
        return 'business.report.prev_expense';
      case 'revenue':
        return 'business.report.revenue';
      case 'direct_expense':
        return 'business.report.direct_expense';
      case 'margin':
        return 'business.report.margin';
      case 'margin_percent':
        return 'business.report.margin_percent';
      case 'in':
        return 'business.report.in';
      case 'out':
        return 'business.report.out';
      case 'transfer':
        return 'business.report.transfer';
      case 'months':
        return 'reports.monthly_trends';
      case 'categories':
      case 'dimensions':
        return 'business.report.category';
      case 'summary':
        return 'business.report.details';
      case 'taxable_income':
        return 'business.report.taxable_income';
      case 'deductible_expense':
        return 'business.report.deductible_expense';
      case 'tax_base':
        return 'business.report.tax_base';
      default:
        final human = key.replaceAll('_', ' ').trim();
        if (human.isEmpty) return key;
        return human[0].toUpperCase() + human.substring(1);
    }
  }

  static String _fmt(dynamic value, [String? key]) {
    if (value == null) return '-';
    if ((key == 'count' || key == 'pending') && value is num) {
      return value.round().toString();
    }
    if ((key == 'percent' || key == 'margin_percent') && value is num) {
      final v = value.toDouble();
      final s = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
      return '$s%';
    }
    if (value is num) {
      final s = value.toStringAsFixed(2);
      final parts = s.split('.');
      final whole = parts[0].replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (m) => '${m[1]} ',
      );
      if (!shouldShowKopeksInReports()) return whole;
      return '$whole,${parts.length > 1 ? parts[1] : '00'}';
    }
    return value.toString();
  }

  String _hintFor(String type) {
    final index = _reports.indexOf(type);
    return index >= 0 ? _hints[index] : 'business.report.hint1';
  }

  /// Отчёт 7 (R8) — только для контрагентов, отчёт 8 (R10) — только для проектов.
  /// Нумерация при этом не меняется: скрытый пункт просто не рисуется.
  bool _isHidden(String type) =>
      (type == 'R10' && _dimension == 'contractor');

  @override
  void dispose() {
    _taxRateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _reports.where((type) => !_isHidden(type)).toList();
    return ScreenScaffold(
      title: context.tr('reports.title'),
      scrollable: false,
      showBackButton: widget.showBackButton,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          ScreenHint(
              hintId: 'business_reports',
              text: context.tr('business.hint.reports')),
          const SizedBox(height: 12),

          Text(context.tr('business.report.period'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton(icon: const Icon(Icons.chevron_left), onPressed: _prevMonth, padding: EdgeInsets.zero, constraints: const BoxConstraints()),
              Expanded(
                child: Text(
                  _periodLabel(),
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: AppColors.textFor(context)),
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(icon: const Icon(Icons.chevron_right), onPressed: _nextMonth, padding: EdgeInsets.zero, constraints: const BoxConstraints()),
              TextButton.icon(
                icon: Icon(_isCustomPeriod ? Icons.clear : Icons.date_range, size: 20, color: _isCustomPeriod ? AppColors.danger : AppColors.primary),
                label: Text(
                  _isCustomPeriod ? context.tr('reports.clear_period') : context.tr('reports.choose_period'),
                  style: Theme.of(context).textTheme.bodySmall!.copyWith(color: _isCustomPeriod ? AppColors.danger : AppColors.primary),
                ),
                onPressed: _isCustomPeriod
                    ? () {
                        setState(() { _customFrom = null; _customTo = null; _preset = null; });
                        _load();
                      }
                    : _pickPeriod,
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

          GestureDetector(
            onTap: () => _showGroupPicker(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.cardFor(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderFor(context)),
              ),
              child: Row(
                children: [
                  Icon(Icons.category_outlined, size: 18, color: AppColors.textSecondaryFor(context)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      context.tr(_selectedGroup.labelKey),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textFor(context), fontWeight: FontWeight.w500),
                    ),
                  ),
                  Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppColors.textSecondaryFor(context)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          Text(context.tr('business.report.select'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),

          // Каждый отчёт раскрывается сразу под своим пунктом.
          // Скрытые отчёты не оставляют пропусков в нумерации.
          for (var i = 0; i < visible.length; i++) ...[
            _reportTile(context, visible[i], i + 1),
            if (_type == visible[i]) ...[
              if (_type == 'R10' && _dimension == 'project')
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                  child: _projectSelector(context),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 0, 10),
                child: _resultBlock(context),
              ),
            ],
          ],
        ],
      ),
    );
  }

  String _reportBase(String s) {
    for (final sep in [' по ', ' by ', ' par ', ' per ', ' por ', ' nach ', ' için ', ' según ']) {
      final i = s.indexOf(sep);
      if (i > 0) return s.substring(0, i);
    }
    return s;
  }

  String _reportTitle(BuildContext context, String type) {
    final g = _selectedGroup.name;
    final by = context.tr('business.report.by_group.$g');
    final gl = context.tr('business.group.$g');
    switch (type) {
      case 'R1': return '${_reportBase(context.tr('business.report.r1'))} $by';
      case 'R2': return '${_reportBase(context.tr('business.report.r2'))} $by';
      case 'R3': return '${_reportBase(context.tr('business.report.r3'))} $by';
      case 'R4': return '$gl → ${context.tr('operations.category')}';
      case 'R5': return '${context.tr('operations.category')} → $gl';
      case 'R7': return '${_reportBase(context.tr('business.report.r7'))} $by';
      case 'R8': return '${_reportBase(context.tr('business.report.r8'))} $by';
      case 'R10': return context.tr('business.report.r10');
      case 'R11': return '${_reportBase(context.tr('business.report.r11'))} $by';
      case 'R12': return context.tr('business.report.r12');
      default: return context.tr('business.report.${type.toLowerCase()}');
    }
  }

  Widget _reportTile(BuildContext context, String type, int number) {
    final selected = _type == type;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: InkWell(
          onTap: () {
            if (selected) {
              setState(() => _type = '');
              return;
            }
            setState(() {
              _type = type;
              if (type == 'R3') {
                _preset = 'year';
                _customFrom = null;
                _customTo = null;
              }
              if (type == 'R8') {
                _preset = 'month';
                _customFrom = null;
                _customTo = null;
                _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
              }
            });
            _load();
          },
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.primary.withValues(alpha: 0.18)
                      : AppColors.textSecondaryFor(context).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  '$number',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppColors.primary : AppColors.textSecondaryFor(context),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _reportTitle(context, type),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            color: AppColors.textFor(context),
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.tr(_hintFor(type)),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondaryFor(context),
                            height: 1.2,
                          ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                size: 22,
                color: selected ? AppColors.primary : AppColors.textSecondaryFor(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _projectSelector(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Icon(Icons.filter_list, size: 16, color: AppColors.textSecondaryFor(context)),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButton<int>(
              value: _selectedProjectId,
              isExpanded: true,
              underline: const SizedBox.shrink(),
              hint: Text(context.tr('business.report.select_project')),
              items: [
                for (final d in _projects.where((d) => d.group == _selectedGroup))
                  DropdownMenuItem<int>(value: d.tagId, child: Text(d.name, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (value) {
                setState(() => _selectedProjectId = value);
                _load();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultBlock(BuildContext context) {
    if (_loading) {
      return const AppCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (_error != null) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('business.report.error'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.expense)),
            const SizedBox(height: 6),
            Text(_error!, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: _load, child: Text(context.tr('business.report.retry'))),
          ],
        ),
      );
    }
    if (_needsProjectSelection) {
      return AppCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Text(context.tr('business.report.select_project_hint'),
              style: Theme.of(context).textTheme.bodyMedium),
        ),
      );
    }
    final rows = _result?.rows ?? const <Map<String, dynamic>>[];
    final canShowEmptyTable = const {'R1', 'R3', 'R8', 'R11'}.contains(_type);
    if (rows.isEmpty && !canShowEmptyTable) {
      return AppCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Text(context.tr('business.report.empty'),
              style: Theme.of(context).textTheme.bodyMedium),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._reportBody(context, rows),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(context.tr('business.report.empty'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondaryFor(context))),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _export,
          icon: const Icon(Icons.download_outlined, size: 18),
          label: Text(context.tr('business.export_csv')),
        ),
      ],
    );
  }

  List<Widget> _reportBody(BuildContext context, List<Map<String, dynamic>> rows) {
    switch (_type) {
      case 'R1': return _r1(context, rows);
      case 'R2': return _r2(context, rows);
      case 'R3': return _r3(context, rows);
      case 'R4': return _r4r5(context, rows, drillKey: 'categories');
      case 'R5': return _r4r5(context, rows, drillKey: 'dimensions');
      case 'R7': return _r7(context, rows);
      case 'R8': return _r8(context, rows);
      case 'R10': return _r10(context, rows);
      case 'R11': return _r11(context, rows);
      case 'R12': return _r12(context, rows);
      default: return [for (final row in rows) _genericRowCard(context, row)];
    }
  }

  static const _chartColors = <Color>[
    Color(0xFF4CAF50), Color(0xFF2196F3), Color(0xFFFF9802),
    Color(0xFF9C27B0), Color(0xFF00BCD4), Color(0xFFE91E63),
    Color(0xFF795548), Color(0xFF607D8B),
  ];

  double _income(Map<String, dynamic> row) {
    for (final k in const ['income', 'in', 'revenue']) {
      final v = _num(row, k);
      if (v != 0 || row.containsKey(k)) return v;
    }
    return 0;
  }

  double _expense(Map<String, dynamic> row) {
    for (final k in const ['expense', 'out', 'direct_expense']) {
      final v = _num(row, k);
      if (v != 0 || row.containsKey(k)) return v;
    }
    return 0;
  }

  double _num(Map<String, dynamic> row, String key) {
    final v = row[key];
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v.replaceAll(',', '.')) ?? 0;
    return 0;
  }
  String _title(Map<String, dynamic> row) {
    final t = row['title']?.toString() ?? row['month']?.toString() ?? '';
    if (t == 'Без разреза' || t == 'Без подтипа') return context.tr('business.report.no_dimension');
    return t;
  }

  // R1: Доходы/расходы по разрезу — таблица + итоги
  List<Widget> _r1(BuildContext context, List<Map<String, dynamic>> rows) {
    double ti = 0, te = 0;
    for (final r in rows) { ti += _income(r); te += _expense(r); }
    final tp = ti - te;
    String pctText(double income, double expense, double profit) {
      final p = income > 0 ? (profit / income * 100) : 0.0;
      return '${p.toStringAsFixed(0)}%';
    }
    const flex = <int>[3, 3, 3, 3, 2];
    return [
      _kpiRow(context, [
        _Kpi(context.tr('business.report.income'), ti, AppColors.success),
        _Kpi(context.tr('business.report.expense'), te, AppColors.expense),
        _Kpi(context.tr('business.report.profit'), tp, tp >= 0 ? AppColors.success : AppColors.expense),
      ]),
      const SizedBox(height: 8),
      AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _tableHeaderFlex(context, [
            context.tr('business.group.${_selectedGroup.name}'),
            context.tr('business.report.income'),
            context.tr('business.report.expense'),
            context.tr('business.report.profit'),
            context.tr('business.report.margin_percent'),
          ], flex),
          const Divider(height: 16),
          for (final r in rows)
            () {
              final income = _income(r);
              final expense = _expense(r);
              final profit = income - expense;
              final isNoDim = r['title']?.toString() == 'Без разреза' || r['title']?.toString() == 'Без подтипа';
              return _tableRowFlex(context, [
                _title(r),
                _fmt(income),
                _fmt(expense),
                _fmt(profit),
                pctText(income, expense, profit),
              ], flex, onTap: _title(r).isNotEmpty && !isNoDim ? () => _openOps(_title(r), tagId: r["id"] is int ? r["id"] as int : int.tryParse(r["id"]?.toString() ?? "")) : null);
            }(),
          const Divider(height: 16),
          _tableRowFlex(context, [context.tr('reports.total'), _fmt(ti), _fmt(te), _fmt(tp), pctText(ti, te, tp)], flex, bold: true),
        ]),
      ),
    ];
  }

  // R2: Структура — pie + доли
  List<Widget> _r2(BuildContext context, List<Map<String, dynamic>> rows) {
    final slices = <({String label, double value, Color color})>[];
    double total = 0;
    // Prefer expense structure; if no expenses, fall back to income.
    final useIncome = rows.fold<double>(0, (s, r) => s + _num(r, 'expense')) <= 0;
    for (var i = 0; i < rows.length; i++) {
      final v = useIncome ? _num(rows[i], 'income') : _num(rows[i], 'expense');
      if (v <= 0) continue;
      total += v;
      slices.add((label: _title(rows[i]), value: v, color: _chartColors[i % _chartColors.length]));
    }
    final kpiLabel = useIncome ? 'business.report.income' : 'business.report.expense';
    final kpiColor = useIncome ? AppColors.success : AppColors.expense;
    return [
      if (slices.isNotEmpty) _kpiRow(context, [
        _Kpi(context.tr(kpiLabel), total, kpiColor),
      ]),
      if (slices.isNotEmpty) const SizedBox(height: 8),
      if (slices.isNotEmpty) AppCard(
        child: Column(children: [
          SimplePieChart(slices: slices, size: 180, showPercentages: true),
          const SizedBox(height: 12),
          for (final s in slices) _shareRow(context, s.label, s.value, total, s.color),
        ]),
      ),
      if (slices.isEmpty) _emptyCard(context),
    ];
  }

  // R3: Динамика по месяцам
  List<Widget> _r3(BuildContext context, List<Map<String, dynamic>> rows) {
    final maxVal = rows.fold<double>(0, (m, r) {
      final inc = _num(r, 'income');
      final exp = _num(r, 'expense');
      final v = [inc, exp, (inc - exp).abs()].reduce((a, b) => a > b ? a : b);
      return v > m ? v : m;
    });
    return [
      _kpiRow(context, [
        _Kpi(context.tr('business.report.income'), rows.fold(0.0, (s, r) => s + _num(r, 'income')), AppColors.success),
        _Kpi(context.tr('business.report.expense'), rows.fold(0.0, (s, r) => s + _num(r, 'expense')), AppColors.expense),
        _Kpi(context.tr('business.report.profit'), rows.fold(0.0, (s, r) => s + (_num(r, 'income') - _num(r, 'expense'))), AppColors.primary),
      ]),
      const SizedBox(height: 8),
      AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('reports.monthly_trends'), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondaryFor(context), fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          // Chart: income / expense / profit bars with a bottom scroll for many months.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: (rows.length * 52.0).clamp(MediaQuery.of(context).size.width - 80, double.infinity),
              height: 170,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final r in rows) SizedBox(
                  width: 52,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      _barTriple(context, _num(r, 'income'), _num(r, 'expense'), _num(r, 'income') - _num(r, 'expense'), maxVal),
                      const SizedBox(height: 4),
                      Text((r['month']?.toString() ?? '').length >= 7 ? r['month'].toString().substring(5) : (r['month']?.toString() ?? ''), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10)),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _legendDot(context, AppColors.success, context.tr('business.report.income')),
            const SizedBox(width: 10),
            _legendDot(context, AppColors.expense, context.tr('business.report.expense')),
            const SizedBox(width: 10),
            _legendDot(context, AppColors.primary, context.tr('business.report.profit')),
          ]),
          const Divider(height: 20),
          // Table with profit column
          _tableHeader(context, [
            context.tr('business.report.month'),
            context.tr('business.report.income'),
            context.tr('business.report.expense'),
            context.tr('business.report.profit'),
          ]),
          const SizedBox(height: 4),
          for (final r in rows) _tableRow(context, [
            r['month']?.toString() ?? '',
            _fmt(_num(r, 'income')),
            _fmt(_num(r, 'expense')),
            _fmt(_num(r, 'income') - _num(r, 'expense')),
          ]),
        ]),
      ),
    ];
  }

  List<Widget> _r4r5(BuildContext context, List<Map<String, dynamic>> rows, {required String drillKey}) {
    // Matrix: projects (columns) x categories (rows)
    final dims = rows;
    final catNames = <String>[];
    final seen = <String>{};
    for (final r in dims) {
      final items = r[drillKey];
      if (items is List) {
        for (final item in items.whereType<Map>()) {
          final name = (item['title']?.toString() ?? '').trim();
          if (name.isEmpty || !seen.add(name)) continue;
          catNames.add(name);
        }
      }
    }
    if (catNames.isEmpty) {
      // fallback to simple list
      return [
        for (final r in rows) Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_title(r), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ..._genericKv(context, r),
          ])),
        ),
      ];
    }
    double cell(Map<String, dynamic> dim, String cat) {
      final items = dim[drillKey];
      if (items is! List) return 0;
      for (final item in items.whereType<Map>()) {
        if ((item['title']?.toString() ?? '') == cat) {
          final inc = _num(item.cast<String, dynamic>(), 'income');
          final exp = _num(item.cast<String, dynamic>(), 'expense');
          return (inc - exp);
        }
      }
      return 0;
    }
    return [
      AppCard(
        padding: const EdgeInsets.all(12),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: MediaQuery.of(context).size.width - 64),
            child: DataTable(
              columnSpacing: 16,
              horizontalMargin: 8,
              columns: [
                DataColumn(label: Text(context.tr('operations.category'))),
                for (final d in dims) DataColumn(label: SizedBox(width: 120, child: Text(_title(d), maxLines: 3))),
              ],
              rows: [
                for (final cat in catNames) DataRow(cells: [
                  DataCell(Text(cat)),
                  for (final d in dims)
                    DataCell(Text(_fmt(cell(d, cat)), style: TextStyle(color: cell(d, cat) >= 0 ? AppColors.success : AppColors.expense, fontWeight: FontWeight.w600))),
                ]),
              ],
            ),
          ),
        ),
      ),
    ];
  }

  List<Widget> _r7(BuildContext context, List<Map<String, dynamic>> rows) {
    double rev = 0, margin = 0;
    for (final r in rows) { rev += _num(r, 'revenue'); margin += _num(r, 'margin'); }
    final pct = rev > 0 ? margin / rev * 100 : 0.0;
    return [
      _kpiRow(context, [
        _Kpi(context.tr('business.report.revenue'), rev, AppColors.success),
        _Kpi(context.tr('business.report.margin'), margin, margin >= 0 ? AppColors.primary : AppColors.expense),
        _Kpi(context.tr('business.report.margin_percent'), pct, pct >= 0 ? AppColors.primary : AppColors.expense, isPercent: true),
      ]),
      const SizedBox(height: 8),
      for (final r in rows) Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(child: InkWell(
          onTap: _title(r).isNotEmpty && r['title']?.toString() != 'Без разреза' && r['title']?.toString() != 'Без подтипа'
              ? () => _openOps(_title(r), tagId: r['id'] is int ? r['id'] as int : int.tryParse(r['id']?.toString() ?? ''))
              : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_title(r), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            _valueRow(context, 'revenue', _num(r, 'revenue')),
            _valueRow(context, 'direct_expense', _num(r, 'direct_expense')),
            _valueRow(context, 'margin', _num(r, 'margin')),
            _valueRow(context, 'margin_percent', _num(r, 'margin_percent')),
          ]),
        )),
      ),
    ];
  }

  // R8: Контрагенты
  List<Widget> _r8(BuildContext context, List<Map<String, dynamic>> rows) {
    // Categories (vertical) x months (horizontal) when month data exists.
    final hasMonths = rows.any((r) => r['month'] != null || r['months'] is List);
    if (hasMonths) {
      // Build month columns
      final monthNames = <String>[];
      final seenMonths = <String>{};
      for (final r in rows) {
        if (r['months'] is List) {
          for (final m in (r['months'] as List).whereType<Map>()) {
            final mn = m['month']?.toString() ?? '';
            if (mn.isNotEmpty && seenMonths.add(mn)) monthNames.add(mn);
          }
        } else {
          final mn = r['month']?.toString() ?? '';
          if (mn.isNotEmpty && seenMonths.add(mn)) monthNames.add(mn);
        }
      }
      monthNames.sort();
      final sorted = [...rows]..sort((a,b){
        final ai=_num(a,'income'); final bi=_num(b,'income');
        final ae=_num(a,'expense'); final be=_num(b,'expense');
        final ad = (ai-ae); final bd=(bi-be);
        return bd.compareTo(ad);
      });
      double cell(Map<String,dynamic> r, String month){
        if (r['months'] is List) {
          for (final m in (r['months'] as List).whereType<Map>()) {
            if (m['month']?.toString() == month) {
              return _num(m.cast<String,dynamic>(), 'income') - _num(m.cast<String,dynamic>(), 'expense');
            }
          }
          return 0;
        }
        return (r['month']?.toString() == month) ? (_num(r,'income') - _num(r,'expense')) : 0;
      }
      return [AppCard(padding: const EdgeInsets.all(12), child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(
        columnSpacing: 16, horizontalMargin: 8,
        columns: [DataColumn(label: Text(context.tr('operations.category'))), for (final m in monthNames) DataColumn(label: Text(m.length>=7?m.substring(5):m))],
        rows: [for (final r in sorted) DataRow(cells: [DataCell(Text(_title(r))), for (final m in monthNames) DataCell(Text(_fmt(cell(r,m)), style: TextStyle(color: cell(r,m)>=0?AppColors.success:AppColors.expense)))])],
      )))];
    }
    final sorted = [...rows]..sort((a,b){
      final ai=_num(a,'income'); final bi=_num(b,'income');
      if (ai != bi) return bi.compareTo(ai);
      return _num(a,'expense').compareTo(_num(b,'expense'));
    });
    return [
      AppCard(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _tableHeader(context, [context.tr('operations.category'), context.tr('business.report.income'), context.tr('business.report.expense'), context.tr('business.report.profit')]),
        const Divider(height: 16),
        for (final r in sorted) _tableRow(context, [
          _title(r),
          _fmt(_num(r,'income')),
          _fmt(_num(r,'expense')),
          _fmt(_num(r,'income')-_num(r,'expense')),
        ], onTap: _title(r).isNotEmpty && r['title']?.toString() != 'Без разреза' && r['title']?.toString() != 'Без подтипа' ? () => _openOps(_title(r), tagId: r['id'] is int ? r['id'] as int : int.tryParse(r['id']?.toString() ?? '')) : null),
      ])),
    ];
  }

  List<Widget> _r10(BuildContext context, List<Map<String, dynamic>> rows) {
    final widgets = <Widget>[];
    for (final r in rows) {
      final summary = r['summary'] is Map
          ? (r['summary'] as Map).cast<String, dynamic>()
          : r;
      final income = _num(summary, 'income') != 0 ? _num(summary, 'income') : _num(r, 'income');
      final expense = _num(summary, 'expense') != 0 ? _num(summary, 'expense') : _num(r, 'expense');
      final margin = _num(summary, 'margin') != 0
          ? _num(summary, 'margin')
          : (_num(r, 'margin') != 0 ? _num(r, 'margin') : (income - expense));
      final balance = _num(summary, 'balance') != 0 ? _num(summary, 'balance') : _num(r, 'balance');
      widgets.add(AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_title(r), style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        _kpiRow(context, [
          _Kpi(context.tr('business.report.income'), income, AppColors.success),
          _Kpi(context.tr('business.report.expense'), expense, AppColors.expense),
          _Kpi(context.tr('business.report.margin'), margin, margin >= 0 ? AppColors.primary : AppColors.expense),
        ]),
        const SizedBox(height: 8),
        if (balance != 0) _valueRow(context, 'balance', balance),
        ..._genericKv(context, r, extraSkip: const {'income', 'expense', 'margin', 'balance', 'summary'}),
      ])));
      widgets.add(const SizedBox(height: 8));
    }
    return widgets;
  }

  // R11: Кассовый отчёт
  List<Widget> _r11(BuildContext context, List<Map<String, dynamic>> rows) {
    double inc = 0, out = 0;
    for (final r in rows) {
      inc += r.containsKey('in') ? _num(r, 'in') : _num(r, 'income');
      out += r.containsKey('out') ? _num(r, 'out') : _num(r, 'expense');
    }
    return [
      _kpiRow(context, [
        _Kpi(context.tr('business.report.in'), inc, AppColors.success),
        _Kpi(context.tr('business.report.out'), out, AppColors.expense),
      ]),
      const SizedBox(height: 8),
      for (final r in rows) Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(child: InkWell(
          onTap: _title(r).isNotEmpty && r['title']?.toString() != 'Без разреза' && r['title']?.toString() != 'Без подтипа'
              ? () => _openOps(_title(r), tagId: r['id'] is int ? r['id'] as int : int.tryParse(r['id']?.toString() ?? ''))
              : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_title(r).isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(_title(r), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700))),
            ..._genericKv(context, r, extraSkip: const {'in', 'out', 'income', 'expense'}),
          ]),
        )),
      ),
    ];
  }

  // R12: Налоговый помощник
  List<Widget> _r12(BuildContext context, List<Map<String, dynamic>> rows) {
    double taxable = 0, deduct = 0;
    for (final r in rows) {
      taxable += r.containsKey('taxable_income') ? _num(r, 'taxable_income') : _num(r, 'income');
      deduct += r.containsKey('deductible_expense') ? _num(r, 'deductible_expense') : _num(r, 'expense');
    }
    final base = _taxBaseMode == 'profit' ? (taxable - deduct) : taxable;
    final tax = (base > 0 ? base : 0) * _taxRate / 100.0;
    Widget taxChoiceChip(String label, bool selected, VoidCallback onChoose) {
      return ChoiceChip(
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.check, size: 15, color: Colors.white)),
            Text(label, style: TextStyle(fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? Colors.white : AppColors.textFor(context))),
          ],
        ),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppColors.primary,
        backgroundColor: AppColors.backgroundFor(context),
        side: BorderSide(color: selected ? AppColors.primary : Theme.of(context).dividerColor),
        onSelected: (_) => onChoose(),
      );
    }
    Widget rateChip(String label, double? value) {
      final selected = value == null ? _taxCustomRate : (!_taxCustomRate && _taxRate == value);
      final text = value == null && _taxCustomRate
          ? '$label (${_taxRate.toStringAsFixed(_taxRate == _taxRate.roundToDouble() ? 0 : 2)}%)'
          : label;
      return taxChoiceChip(text, selected, () => setState(() {
        if (value == null) {
          _taxCustomRate = true;
        } else {
          _taxCustomRate = false;
          _taxRate = value;
          _taxRateCtrl.text = value.toStringAsFixed(0);
        }
      }));
    }
    return [
      AppCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          child: Text(
            context.tr('business.report.tax_note'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondaryFor(context)),
          ),
        ),
      ),
      const SizedBox(height: 8),
      AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('business.report.tax_base_mode'), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            taxChoiceChip(context.tr('business.report.tax_base_income'), _taxBaseMode == 'income', () => setState(() => _taxBaseMode = 'income')),
            taxChoiceChip(context.tr('business.report.tax_base_profit'), _taxBaseMode == 'profit', () => setState(() => _taxBaseMode = 'profit')),
          ]),
          const SizedBox(height: 12),
          Text(context.tr('business.report.tax_rate'), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            rateChip('1%', 1),
            rateChip('4%', 4),
            rateChip('6%', 6),
            rateChip('15%', 15),
            rateChip(context.tr('common.custom'), null),
          ]),
          if (_taxCustomRate) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: 160,
              child: TextField(
                controller: _taxRateCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: context.tr('business.report.tax_rate'),
                  suffixText: '%',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onChanged: (v) {
                  final normalized = v.trim().replaceAll(',', '.').replaceAll('%', '');
                  final n = double.tryParse(normalized);
                  if (n != null && n >= 0 && n <= 100) {
                    setState(() => _taxRate = n);
                  }
                },
              ),
            ),
          ],
        ]),
      ),
      const SizedBox(height: 8),
      _kpiRow(context, [
        _Kpi(context.tr('business.report.taxable_income'), taxable, AppColors.success),
        _Kpi(context.tr('business.report.deductible_expense'), deduct, AppColors.expense),
        _Kpi(context.tr('business.report.tax_base'), base, base >= 0 ? AppColors.primary : AppColors.expense),
      ]),
      const SizedBox(height: 8),
      AppCard(padding: const EdgeInsets.all(12), child: Row(children: [
        Expanded(child: Text(context.tr('business.report.tax_amount'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
        Text(_fmt(tax), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.primary)),
      ])),
      const SizedBox(height: 8),
      _r12MonthlyCard(context, rows),
      const SizedBox(height: 8),
      for (final r in rows) Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(child: InkWell(
          onTap: _title(r).isNotEmpty && r['title']?.toString() != 'Без разреза' && r['title']?.toString() != 'Без подтипа'
              ? () => _openOps(_title(r), tagId: r['id'] is int ? r['id'] as int : int.tryParse(r['id']?.toString() ?? ''))
              : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_title(r).isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(_title(r), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700))),
            _valueRow(context, 'taxable_income', r.containsKey('taxable_income') ? _num(r, 'taxable_income') : _num(r, 'income')),
            _valueRow(context, 'deductible_expense', r.containsKey('deductible_expense') ? _num(r, 'deductible_expense') : _num(r, 'expense')),
            _valueRow(context, 'tax_base', (r.containsKey('taxable_income') ? _num(r, 'taxable_income') : _num(r, 'income')) - (r.containsKey('deductible_expense') ? _num(r, 'deductible_expense') : _num(r, 'expense'))),
            ..._genericKv(context, r, extraSkip: const {'income', 'expense', 'balance', 'taxable_income', 'deductible_expense', 'tax_base', 'months', 'categories'}),
          ]),
        )),
      ),
    ];
  }

  Widget _r12MonthlyCard(BuildContext context, List<Map<String, dynamic>> rows) {
    final monthsRaw = rows.isNotEmpty ? rows.first['months'] : null;
    final monthMap = <String, Map<String, dynamic>>{};
    if (monthsRaw is List) {
      for (final item in monthsRaw) {
        if (item is Map<String, dynamic>) {
          final rawKey = item['month']?.toString();
          if (rawKey != null && rawKey.isNotEmpty) {
            final key = rawKey.length >= 7 ? rawKey.substring(0, 7) : rawKey;
            monthMap[key] = item;
          }
        }
      }
    }

    final months = <DateTime>[];
    final from = _from();
    final to = _to();
    if (_preset == 'all' && !_isCustomPeriod) {
      final keys = monthMap.keys.toList()..sort();
      if (keys.isEmpty) {
        for (var i = 11; i >= 0; i--) {
          months.add(DateTime(_selectedMonth.year, _selectedMonth.month - i, 1));
        }
      } else {
        for (final key in keys) {
          final parsed = DateTime.tryParse(key.length >= 7 ? key.substring(0, 7) : key);
          if (parsed != null) months.add(DateTime(parsed.year, parsed.month, 1));
        }
      }
    } else {
      final start = DateTime(from.year, from.month, 1);
      final end = DateTime(to.year, to.month, 1);
      for (var m = start; !m.isAfter(end) && months.length < 24; m = DateTime(m.year, m.month + 1, 1)) {
        months.add(m);
      }
    }

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${context.tr('reports.monthly_trends')} ${_periodYearLabel()}', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        _tableHeader(context, [
          context.tr('business.report.month'),
          context.tr('business.report.tax_base'),
          context.tr('business.report.tax_amount'),
        ]),
        const Divider(height: 12),
        for (final m in months) ...[
          () {
            final key = '${m.year.toString().padLeft(4, '0')}-${m.month.toString().padLeft(2, '0')}';
            final row = monthMap[key];
            final income = row == null ? 0.0 : _num(row, 'income');
            final expense = row == null ? 0.0 : _num(row, 'expense');
            final base = _taxBaseMode == 'profit' ? (income - expense) : income;
            final tax = (base > 0 ? base : 0) * _taxRate / 100.0;
            return _tableRow(context, [
              '${m.month.toString().padLeft(2, '0')}.${m.year.toString().substring(2)}',
              _fmt(base),
              _fmt(tax),
            ], bold: m.month == _selectedMonth.month && m.year == _selectedMonth.year);
          }(),
        ],
      ]),
    );
  }

  String _periodYearLabel() {
    if (_isCustomPeriod) {
      final from = _customFrom;
      final to = _customTo;
      if (from != null && to != null) return '${from.year}';
      if (from != null) return '${from.year}';
      if (to != null) return '${to.year}';
    }
    return '${_selectedMonth.year}';
  }

  List<Widget> _genericKv(BuildContext context, Map<String, dynamic> row, {Set<String> extraSkip = const {}}) {
    final widgets = <Widget>[];
    for (final e in row.entries) {
      if (_skipKeys.contains(e.key) || e.key == 'month' || extraSkip.contains(e.key)) continue;
      if (e.value is List) {
        widgets.add(_nested(context, e.key, e.value as List));
      } else if (e.value is Map) {
        widgets.add(_nested(context, e.key, <dynamic>[e.value]));
      } else {
        widgets.add(_valueRow(context, e.key, e.value));
      }
    }
    return widgets;
  }

  Widget _genericRowCard(BuildContext context, Map<String, dynamic> row) {
    var title = _title(row);
    final isNoDim = row['title']?.toString() == 'Без разреза';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        child: InkWell(
          onTap: title.isEmpty || isNoDim ? null : () => _openOps(title, tagId: row['id'] is int ? row['id'] as int : int.tryParse(row['id']?.toString() ?? '')),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (title.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(title, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: isNoDim ? AppColors.textSecondaryFor(context) : AppColors.textFor(context)))),
            ..._genericKv(context, row),
          ]),
        ),
      ),
    );
  }

  void _openOps(String tagName, {int? tagId}) => Navigator.pushNamed(
        context,
        '/operations',
        arguments: <String, dynamic>{
          'tagName': tagName,
          if (tagId != null) 'tagId': tagId,
        },
      );

  Widget _kpiRow(BuildContext context, List<_Kpi> kpis) {
    return Row(children: [
      for (var i = 0; i < kpis.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(child: AppCard(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(kpis[i].label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondaryFor(context))),
          const SizedBox(height: 4),
          Text(kpis[i].isPercent
              ? '${kpis[i].value == kpis[i].value.roundToDouble() ? kpis[i].value.toStringAsFixed(0) : kpis[i].value.toStringAsFixed(1)}%'
              : _fmt(kpis[i].value), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: kpis[i].color)),
        ]))),
      ],
    ]);
  }

  Widget _tableHeaderFlex(BuildContext context, List<String> cols, List<int> flex) {
    return Row(children: [
      for (var i = 0; i < cols.length; i++)
        Expanded(
          flex: flex[i],
          child: Text(cols[i], textAlign: i == 0 ? TextAlign.left : TextAlign.right, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600, color: AppColors.textSecondaryFor(context))),
        ),
    ]);
  }

  Widget _tableRowFlex(BuildContext context, List<String> cols, List<int> flex, {bool bold = false, VoidCallback? onTap}) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        for (var i = 0; i < cols.length; i++)
          Expanded(
            flex: flex[i],
            child: Text(cols[i], textAlign: i == 0 ? TextAlign.left : TextAlign.right, maxLines: i == 0 ? 3 : 2, overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12, fontWeight: bold ? FontWeight.w700 : FontWeight.w500)),
          ),
      ]),
    );
    return onTap != null ? InkWell(onTap: onTap, child: row) : row;
  }

  Widget _tableHeader(BuildContext context, List<String> cols) {
    return Row(children: [
      Expanded(flex: 3, child: Text(cols[0], style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600, color: AppColors.textSecondaryFor(context)))),
      for (var i = 1; i < cols.length; i++) Expanded(flex: 2, child: Text(cols[i], textAlign: TextAlign.right, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600, color: AppColors.textSecondaryFor(context)))),
    ]);
  }

  Widget _tableRow(BuildContext context, List<String> cols, {bool bold = false, bool accentLast = false, VoidCallback? onTap}) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(flex: 3, child: Text(cols[0], maxLines: 3, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: bold ? FontWeight.w700 : FontWeight.w500))),
        for (var i = 1; i < cols.length; i++) Expanded(flex: 2, child: Text(cols[i], textAlign: TextAlign.right, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: bold || (accentLast && i == cols.length - 1) ? FontWeight.w700 : FontWeight.w500))),
      ]),
    );
    return onTap != null ? InkWell(onTap: onTap, child: row) : row;
  }

  Widget _shareRow(BuildContext context, String label, double value, double total, Color color) {
    final pct = total > 0 ? value / total * 100 : 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(children: [
        Row(children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall)),
          Text('${pct.toStringAsFixed(0)}%  ${_fmt(value)}', style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 4),
        ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: (pct / 100).clamp(0.0, 1.0), minHeight: 6, backgroundColor: color.withValues(alpha: 0.15), valueColor: AlwaysStoppedAnimation(color))),
      ]),
    );
  }

  Widget _barTriple(BuildContext context, double income, double expense, double profit, double maxVal) {
    double h(double v) => maxVal > 0 ? (v.abs() / maxVal * 100).clamp(2.0, 100.0) : 2.0;
    return SizedBox(height: 110, child: Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.center, children: [
      Container(width: 12, height: h(income), decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.85), borderRadius: const BorderRadius.vertical(top: Radius.circular(4)))),
      const SizedBox(width: 2),
      Container(width: 12, height: h(expense), decoration: BoxDecoration(color: AppColors.expense.withValues(alpha: 0.85), borderRadius: const BorderRadius.vertical(top: Radius.circular(4)))),
      const SizedBox(width: 2),
      Container(width: 12, height: h(profit), decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.9), borderRadius: const BorderRadius.vertical(top: Radius.circular(4)))),
    ]));
  }

  Widget _legendDot(BuildContext context, Color color, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
    const SizedBox(width: 4),
    Text(label, style: Theme.of(context).textTheme.bodySmall),
  ]);

  Widget _emptyCard(BuildContext context) => AppCard(child: Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text(context.tr('business.report.empty'))));

  Widget _valueRow(BuildContext context, String key, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        Expanded(child: Text(context.tr(_label(key)), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondaryFor(context)))),
        Text(_fmt(value, key), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
      ]),
    );
  }

  Widget _nested(BuildContext context, String key, List values) {
    if (values.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr(_label(key)), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondaryFor(context), fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        for (final item in values)
          if (item is Map) ...[
            Padding(padding: const EdgeInsets.only(left: 8, top: 4), child: Text(item['title']?.toString() ?? item['month']?.toString() ?? '', style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600))),
            for (final entry in item.entries)
              if (!_skipKeys.contains(entry.key) && entry.key != 'month' && entry.key != 'title' && entry.value is! List && entry.value is! Map)
                Padding(padding: const EdgeInsets.only(left: 16), child: _valueRow(context, entry.key, entry.value)),
          ],
      ]),
    );
  }
}

class _Kpi {
  final String label;
  final double value;
  final Color color;
  final bool isPercent;
  const _Kpi(this.label, this.value, this.color, {this.isPercent = false});
}
