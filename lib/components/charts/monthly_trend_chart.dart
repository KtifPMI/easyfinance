import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/currency_rate_service.dart';
import '../../store/finance_store.dart';
import '../../theme/theme.dart';
import '../common/app_card.dart';

/// Совмещённый график «Доходы / Расходы / Прибыль» за период в месяцах.
///
/// Столбцы — расходы, линии — доходы и прибыль. Раньше жил внутри
/// `ReportsScreen` как приватный метод; вынесен, чтобы главная страница
/// бизнес-режима показывала тот же график (ТЗ 5.7, п. 1 правок).
class MonthlyTrendChart extends StatefulWidget {
  /// Начало произвольного периода. Если задано — ряд строится от него.
  final DateTime? from;

  /// Конец произвольного периода. Если задан — ряд строится до него.
  final DateTime? to;

  /// Месяц-якорь: когда [from] и [to] не заданы, берём [months] месяцев,
  /// заканчивающихся этим месяцем.
  final DateTime? anchorMonth;

  /// Длина ряда при отсутствии произвольного периода.
  final int months;

  /// Ключ заголовка блока.
  final String titleKey;

  /// Ключ подписи линии «чистого» ряда в легенде. В бизнес-режиме
  /// передаётся 'business.profit' («Прибыль»), у физлица — 'reports.net'.
  final String netLabelKey;

  const MonthlyTrendChart({
    super.key,
    this.from,
    this.to,
    this.anchorMonth,
    this.months = 12,
    this.titleKey = 'reports.monthly_trends',
    this.netLabelKey = 'reports.net',
  });

  @override
  State<MonthlyTrendChart> createState() => _MonthlyTrendChartState();
}

class _MonthlyTrendChartState extends State<MonthlyTrendChart> {
  List<String> _labels = [];
  List<double> _expense = [];
  List<double> _income = [];
  List<double> _net = [];

  List<dynamic>? _cachedOps;
  DateTime? _cachedFrom;
  DateTime? _cachedTo;
  DateTime? _cachedAnchor;
  int? _cachedMonths;

  void _compute(BuildContext context, FinanceStore store) {
    final anchor = widget.anchorMonth ?? DateTime.now();
    if (identical(_cachedOps, store.operations) &&
        _cachedFrom == widget.from &&
        _cachedTo == widget.to &&
        _cachedAnchor == anchor &&
        _cachedMonths == widget.months) {
      return;
    }
    _cachedOps = store.operations;
    _cachedFrom = widget.from;
    _cachedTo = widget.to;
    _cachedAnchor = anchor;
    _cachedMonths = widget.months;

    final months = <DateTime>[];
    final from = widget.from;
    final to = widget.to;
    if (from != null || to != null) {
      final start =
          from != null ? DateTime(from.year, from.month, 1) : DateTime(to!.year, to.month, 1);
      final end = to != null ? DateTime(to.year, to.month, 1) : DateTime(anchor.year, anchor.month, 1);
      var m = start;
      while (!m.isAfter(end)) {
        months.add(m);
        m = DateTime(m.year, m.month + 1, 1);
      }
    } else {
      for (int i = widget.months - 1; i >= 0; i--) {
        months.add(DateTime(anchor.year, anchor.month - i, 1));
      }
    }

    double amtRub(o) {
      final acc = store.getAccount(o.accountId);
      return CurrencyRateService.convert(o.amount, acc?.currency ?? o.currency, 'RUB', store.rates);
    }

    final monthlyData = <String, (double, double)>{};
    for (final o in store.operations.where((o) => !o.isDeleted)) {
      final d = DateTime.tryParse(o.date);
      if (d == null) continue;
      final key = '${d.year}-${d.month}';
      final current = monthlyData[key] ?? (0.0, 0.0);
      final amt = amtRub(o);
      if (o.type == 'income') {
        monthlyData[key] = (current.$1 + amt, current.$2);
      } else {
        monthlyData[key] = (current.$1, current.$2 + amt);
      }
    }

    _labels = [];
    _income = [];
    _expense = [];
    _net = [];
    for (final m in months) {
      final key = '${m.year}-${m.month}';
      final data = monthlyData[key] ?? (0.0, 0.0);
      _labels.add(context.tr('month.short.${m.month}'));
      _income.add(data.$1);
      _expense.add(data.$2);
      _net.add(data.$1 - data.$2);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<FinanceStore>(
      builder: (context, store, _) {
        _compute(context, store);

        const expenseColor = AppColors.expense;
        const incomeColor = AppColors.income;
        const netColor = AppColors.transfer;

        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr(widget.titleKey),
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge!
                      .copyWith(fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
              const SizedBox(height: 12),
              SizedBox(
                height: 220,
                child: LayoutBuilder(
                  builder: (ctx, constraints) => CustomPaint(
                    size: Size(constraints.maxWidth, 220),
                    painter: ComboChartPainter(
                      labels: _labels,
                      expense: _expense,
                      income: _income,
                      net: _net,
                      expenseColor: expenseColor,
                      incomeColor: incomeColor,
                      netColor: netColor,
                      textColor: AppColors.textSecondaryFor(context),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _LegendItem(color: expenseColor, label: context.tr('reports.expense')),
                  const SizedBox(width: 16),
                  _LegendItem(color: incomeColor, label: context.tr('reports.income')),
                  const SizedBox(width: 16),
                  _LegendItem(color: netColor, label: context.tr(widget.netLabelKey)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
            width: 14, height: 14, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontSize: 13, color: AppColors.textSecondaryFor(context))),
      ],
    );
  }
}

String _fmtAxis(double v) {
  final a = v.abs();
  if (a >= 1e6) {
    final m = v / 1e6;
    return '${m.toStringAsFixed((m.abs() % 1).abs() < 1e-9 ? 0 : 1)}M';
  }
  if (a >= 1e3) {
    final k = v / 1e3;
    return '${k.toStringAsFixed((k.abs() % 1).abs() < 1e-9 ? 0 : 1)}K';
  }
  return v.round().toString();
}

class ComboChartPainter extends CustomPainter {
  ComboChartPainter({
    required this.labels,
    required this.expense,
    required this.income,
    required this.net,
    required this.expenseColor,
    required this.incomeColor,
    required this.netColor,
    required this.textColor,
  });

  final List<String> labels;
  final List<double> expense;
  final List<double> income;
  final List<double> net;
  final Color expenseColor;
  final Color incomeColor;
  final Color netColor;
  final Color textColor;

  @override
  void paint(Canvas canvas, Size size) {
    final n = labels.length;
    if (n == 0) return;
    const left = 44.0;
    const right = 8.0;
    const top = 12.0;
    const bottom = 22.0;
    final plotW = size.width - left - right;
    final plotH = size.height - top - bottom;

    final all = <double>[...expense, ...income, ...net];
    double maxAbs = 0;
    for (final v in all) {
      final a = v.abs();
      if (a > maxAbs) maxAbs = a;
    }
    final hi = maxAbs <= 0 ? 1.0 : maxAbs;
    final lo = -hi;
    final span = hi - lo;

    double yFor(double v) => top + (hi - v) / span * plotH;

    final gridPaint = Paint()
      ..color = textColor.withValues(alpha: 0.25)
      ..strokeWidth = 1;
    final axisPaint = Paint()
      ..color = textColor.withValues(alpha: 0.5)
      ..strokeWidth = 1;

    final zeroY = yFor(0.0);
    final tickVals = [-hi, -hi / 2, 0.0, hi / 2, hi];
    for (final tv in tickVals) {
      final y = yFor(tv);
      canvas.drawLine(Offset(left, y), Offset(size.width - right, y), tv == 0 ? axisPaint : gridPaint);
      final tp = TextPainter(
        text: TextSpan(text: _fmtAxis(tv), style: TextStyle(fontSize: 9, color: textColor)),
        textAlign: TextAlign.right,
        textDirection: ui.TextDirection.ltr,
      );
      tp.layout();
      tp.paint(canvas, Offset(left - 6 - tp.width, y - tp.height / 2));
    }
    canvas.drawLine(Offset(left, top), Offset(left, size.height - bottom), axisPaint);

    final colW = plotW / n;
    final barW = colW * 0.5;
    final barPaint = Paint()..color = expenseColor;
    for (int i = 0; i < n; i++) {
      final cx = left + (i + 0.5) * colW;
      final y = yFor(expense[i]);
      final topY = expense[i] >= 0 ? y : zeroY;
      final botY = expense[i] >= 0 ? zeroY : y;
      canvas.drawRect(Rect.fromLTRB(cx - barW / 2, topY, cx + barW / 2, botY), barPaint);
    }

    void drawLine(List<double> values, Color color) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      final path = Path();
      for (int i = 0; i < n; i++) {
        final cx = left + (i + 0.5) * colW;
        final y = yFor(values[i]);
        if (i == 0) {
          path.moveTo(cx, y);
        } else {
          path.lineTo(cx, y);
        }
      }
      canvas.drawPath(path, paint);
      final dot = Paint()..color = color;
      for (int i = 0; i < n; i++) {
        final cx = left + (i + 0.5) * colW;
        canvas.drawCircle(Offset(cx, yFor(values[i])), 2.5, dot);
      }
    }

    drawLine(income, incomeColor);
    drawLine(net, netColor);

    final textStyle = TextStyle(fontSize: 9, color: textColor);
    for (int i = 0; i < n; i++) {
      final cx = left + (i + 0.5) * colW;
      final tp = TextPainter(
        text: TextSpan(text: labels[i], style: textStyle),
        textAlign: TextAlign.center,
        textDirection: ui.TextDirection.ltr,
      );
      tp.layout();
      tp.paint(canvas, Offset(cx - tp.width / 2, size.height - bottom + 4));
    }
  }

  @override
  bool shouldRepaint(covariant ComboChartPainter old) {
    if (old.labels.length != labels.length ||
        old.expense.length != expense.length ||
        old.income.length != income.length ||
        old.net.length != net.length) {
      return true;
    }
    for (int i = 0; i < labels.length; i++) {
      if (old.labels[i] != labels[i] ||
          old.expense[i] != expense[i] ||
          old.income[i] != income[i] ||
          old.net[i] != net[i]) {
        return true;
      }
    }
    return old.expenseColor != expenseColor ||
        old.incomeColor != incomeColor ||
        old.netColor != netColor ||
        old.textColor != textColor;
  }
}
