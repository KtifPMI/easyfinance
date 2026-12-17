import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:provider/provider.dart';
import '../../components/common/app_card.dart';
import '../../components/common/progress_bar.dart';
import '../../store/finance_store.dart';
import '../../theme/theme.dart';
import 'business_directory_screen.dart';
import 'data/dimensions_repository.dart';
import 'data/reports_api_repository.dart';
import 'models/dimension.dart';
import 'mock_data.dart';
import '../screens/budget/plan_screen.dart';
import '../utils/format.dart';

/// Шапка организации: что это за аккаунт, тариф, куда переходить.
///
/// Заменяет личный заголовок (ТЗ 5.2, 6).
class BusinessOrgHeader extends StatelessWidget {
  const BusinessOrgHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<FinanceStore>();
    final user = store.currentUser;
    final name = (user?.name.isNotEmpty ?? false) ? user!.name : BusinessMockData.orgName;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primaryLightFor(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.business_center, color: AppColors.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .bodyLarge!
                            .copyWith(fontWeight: FontWeight.w700, color: AppColors.textFor(context))),
                    const SizedBox(height: 2),
                    Text(
                      '${BusinessMockData.orgForm} · ${BusinessMockData.orgCurrency}',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall!
                          .copyWith(color: AppColors.textSecondaryFor(context)),
                    ),
                  ],
                ),
              ),
              _badge(context, context.tr('business.badge'), AppColors.primary),
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: AppColors.borderFor(context)),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.verified_outlined, size: 16, color: AppColors.success),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${context.tr('business.tariff')} · ${context.tr('business.tariff_until')} ${BusinessMockData.tariffUntil}',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall!
                      .copyWith(color: AppColors.textSecondaryFor(context)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _badge(BuildContext context, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
    );
  }
}

/// Сводка бюджета на главной бизнес-режима: доход / расход / чистый доход
/// с прогнозом месяца — в том же виде, что карточки бюджетов на «Плане»
/// (факт / план, полоса прогресса, строка «Прогноз NN%»).
///
/// План берётся из бюджетов пользователя; если бюджетов нет — подставляются
/// демо-планы мокапа, чтобы карточка не была пустой.
class BusinessBudgetSummary extends StatelessWidget {
  const BusinessBudgetSummary({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<FinanceStore>();
    final incomePlan = store.budgets
        .where((b) => store.getCategory(b.categoryId)?.type == 'income')
        .fold<double>(0, (s, b) => s + b.limit);
    final expensePlan = store.budgets
        .where((b) => store.getCategory(b.categoryId)?.type != 'income')
        .fold<double>(0, (s, b) => s + b.limit);
    final hasPlans = incomePlan > 0 || expensePlan > 0;

    if (!hasPlans) {
      return AppCard(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(context.tr('budget.empty_title'),
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium!
                  .copyWith(color: AppColors.textSecondaryFor(context))),
        ),
      );
    }

    final planIncome = incomePlan;
    final planExpense = expensePlan;

    final factIncome = store.monthIncome;
    final factExpense = store.monthExpense;
    final netFact = factIncome - factExpense;
    final netPlan = planIncome - planExpense;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PlanScreen())),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(context.tr('business.budget_summary'),
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge!
                      .copyWith(fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
              Icon(Icons.chevron_right, size: 20, color: AppColors.textSecondaryFor(context)),
            ],
          ),
        const SizedBox(height: 8),
        _summaryItem(
          context,
          store,
          title: context.tr('home.income'),
          icon: Icons.arrow_upward,
          accent: AppColors.success,
          fact: factIncome,
          plan: planIncome,
          higherIsBetter: true,
        ),
        const SizedBox(height: 8),
        _summaryItem(
          context,
          store,
          title: context.tr('home.expense'),
          icon: Icons.arrow_downward,
          accent: AppColors.expense,
          fact: factExpense,
          plan: planExpense,
          higherIsBetter: false,
        ),
        const SizedBox(height: 8),
        _summaryItem(
          context,
          store,
          title: context.tr('business.profit'),
          icon: Icons.trending_up,
          accent: netFact >= 0 ? AppColors.success : AppColors.expense,
          fact: netFact,
          plan: netPlan,
          higherIsBetter: true,
        ),
        const SizedBox(height: 16),
      ],
      ),
    );
  }

  Widget _summaryItem(
    BuildContext context,
    FinanceStore store, {
    required String title,
    required IconData icon,
    required Color accent,
    required double fact,
    required double plan,
    required bool higherIsBetter,
  }) {
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final daysPassed = now.day.clamp(1, daysInMonth);
    final forecast = daysPassed > 0 ? fact / daysPassed * daysInMonth : fact;
    final donePct = plan > 0 ? fact / plan * 100 : 0.0;
    final forecastPct = plan > 0 ? forecast / plan * 100 : 0.0;
    // Для дохода/прибыли рост к плану — хорошо, для расхода — наоборот.
    final color = higherIsBetter
        ? (forecastPct < 70
            ? AppColors.expense
            : forecastPct < 90
                ? AppColors.warning
                : AppColors.success)
        : (forecastPct > 100
            ? AppColors.expense
            : forecastPct > 90
                ? AppColors.warning
                : AppColors.success);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium!
                        .copyWith(fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
              ),
              const SizedBox(width: 8),
              Text('${store.fmt(fact)} / ${store.fmt(plan)}',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontSize: 14, color: AppColors.textSecondaryFor(context))),
            ],
          ),
          const SizedBox(height: 8),
          ProgressBar(percent: donePct.clamp(0.0, 100.0), color: color),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(context.tr('budget.forecast'),
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall!
                      .copyWith(color: AppColors.textSecondaryFor(context))),
              Text('${forecastPct.round()}%',
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall!
                      .copyWith(color: color, fontWeight: FontWeight.w600)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Топ-проекты/подразделения по расходам (ТЗ 6: «топ-проекты по расходам»).
class BusinessTopProjectsCard extends StatefulWidget {
  const BusinessTopProjectsCard({super.key});

  @override
  State<BusinessTopProjectsCard> createState() => _BusinessTopProjectsCardState();
}

class _BusinessTopProjectsCardState extends State<BusinessTopProjectsCard> {
  late final Future<_TopProjectsData> _data;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final dimRepo = context.read<DimensionsRepository>();
    final reportsRepo = context.read<ReportsApiRepository>();
    _data = Future.wait([
      dimRepo.get(type: DimensionType.project),
      // Операции часто приходятся на конец прошлого месяца, а «текущий месяц»
      // 1-го числа почти пустой — берём последние 3 месяца, как экран отчётов.
      reportsRepo.getReport(
        type: 'R1',
        dimension: 'project',
        from: DateTime(now.year, now.month - 2, 1),
        to: DateTime(now.year, now.month, now.day),
      ),
    ]).then((values) => _TopProjectsData(
          values[0] as List<Dimension>,
          values[1] as BusinessReportResult,
        ));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_TopProjectsData>(
      future: _data,
      builder: (context, snap) {
        Widget body;
        if (snap.connectionState != ConnectionState.done) {
          body = const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        } else if (snap.hasError) {
          body = Padding(
            padding: const EdgeInsets.all(16),
            child: Text(context.tr('business.error.generic'),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall!
                    .copyWith(color: AppColors.textSecondaryFor(context))),
          );
        } else {
          final data = snap.data!;
          final currency = context.read<FinanceStore>().displayCurrency;
          final amounts = <int, double>{};
          double noDim = 0;
          for (final row in data.report.rows) {
            final income = (row['income'] as num?)?.toDouble() ?? 0;
            final expense = (row['expense'] as num?)?.toDouble() ?? 0;
            final profit = income - expense;
            final id = row['id'];
            if (id is int) {
              amounts[id] = profit;
            } else if (id is String) {
              amounts[int.tryParse(id) ?? -1] = profit;
            } else {
              noDim += profit;
            }
          }
          final rows = data.dimensions
              .where((d) => amounts.containsKey(d.id))
              .toList()
            ..sort((a, b) => (amounts[b.id] ?? 0).compareTo(amounts[a.id] ?? 0));

          if (rows.isEmpty) {
            body = Padding(
              padding: const EdgeInsets.all(16),
              child: Text(context.tr('business.empty'),
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall!
                      .copyWith(color: AppColors.textSecondaryFor(context))),
            );
          } else {
            body = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final d in rows.take(5))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _projectColor(d.group), shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(d.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium!
                                  .copyWith(color: AppColors.textFor(context))),
                        ),
                        const SizedBox(width: 8),
                        Text(formatMoney(amounts[d.id] ?? 0, currency: currency),
                            maxLines: 1,
                            softWrap: false,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium!
                                .copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: (amounts[d.id] ?? 0) >= 0 ? AppColors.success : AppColors.expense,
                                )),
                      ],
                    ),
                  ),
                if (noDim != 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(context.tr('business.report.no_dimension'),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall!
                                  .copyWith(color: AppColors.textSecondaryFor(context))),
                        ),
                        Text(formatMoney(noDim, currency: currency),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall!
                                .copyWith(color: AppColors.textSecondaryFor(context))),
                      ],
                    ),
                  ),
              ],
            );
          }
        }

        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(context.tr('business.top_projects'),
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium!
                          .copyWith(fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
                  GestureDetector(
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const BusinessDirectoryScreen())),
                    child: Text(context.tr('business.all'),
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall!
                            .copyWith(color: AppColors.primary, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              body,
            ],
          ),
        );
      },
    );
  }

  Color _projectColor(DimensionGroup group) {
    switch (group) {
      case DimensionGroup.subdivision:
        return AppColors.transfer;
      case DimensionGroup.branch:
        return AppColors.warning;
      default:
        return AppColors.primary;
    }
  }
}

class _TopProjectsData {
  final List<Dimension> dimensions;
  final BusinessReportResult report;
  const _TopProjectsData(this.dimensions, this.report);
}
