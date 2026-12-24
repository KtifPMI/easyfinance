import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../components/common/app_card.dart';
import '../../components/common/progress_bar.dart';
import '../../components/common/screen_scaffold.dart';
import '../../models/budget.dart';
import '../../models/goal.dart';
import '../../store/finance_store.dart';
import '../../utils/input_formatters.dart';
import '../../theme/theme.dart';
import '../../utils/calc.dart';
import '../../business/business_mode.dart';
import '../../utils/color_utils.dart';
import '../../utils/translate_category.dart';
import '../../utils/category_icons.dart';
import '../goals/add_goal_screen.dart';
import 'add_budget_screen.dart';

class PlanScreen extends StatefulWidget {
  final bool scrollToGoals;
  final bool showBackButton;
  const PlanScreen({super.key, this.scrollToGoals = false, this.showBackButton = true});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

/// `TickerProviderStateMixin` (а не Single): в мокапе бизнес-режима контроллер
/// табов пересоздаётся, а старый уничтожается только после кадра — значит
/// тикеров бывает два одновременно.
class _PlanScreenState extends State<PlanScreen> with TickerProviderStateMixin {
  late TabController _tabCtrl;
  late bool _businessEnabled;

  @override
  void initState() {
    super.initState();
    _businessEnabled = context.read<BusinessMode>().enabled;
    _tabCtrl = _makeController(_businessEnabled);
    if (!_businessEnabled && widget.scrollToGoals) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _tabCtrl.length > 1) _tabCtrl.animateTo(1);
      });
    }
  }

  TabController _makeController(bool business) =>
      TabController(length: business ? 1 : 2, vsync: this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = context.watch<BusinessMode>().enabled;
    if (enabled == _businessEnabled) return;
    _businessEnabled = enabled;
    final old = _tabCtrl;
    _tabCtrl = _makeController(enabled);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !identical(old, _tabCtrl)) old.dispose();
    });
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final businessEnabled = context.watch<BusinessMode>().enabled;
    final tabCtrl = _tabCtrl;
    return Consumer<FinanceStore>(
      builder: (context, store, _) {
        return ScreenScaffold(
          title: context.tr('budget.title'),
          forceLogo: true,
          scrollable: false,
          showBackButton: widget.showBackButton,
          floatingActionButton: FloatingActionButton(
            heroTag: null,
            onPressed: () => _showAddChoice(context),
            child: const Icon(Icons.add),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: AppColors.cardFor(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: TabBar(
                  controller: tabCtrl,
                  labelColor: AppColors.primary,
                  unselectedLabelColor: AppColors.textSecondaryFor(context),
                  indicatorColor: AppColors.primary,
                  indicatorSize: TabBarIndicatorSize.label,
                  tabs: [
                    Tab(text: context.tr('budget.budget')),
                    if (!businessEnabled) Tab(text: context.tr('budget.goals')),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: tabCtrl,
                  children: [
                    _buildBudgetsTab(context, store),
                    if (!businessEnabled) _buildGoalsTab(context, store),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      },
    );
  }

  Widget _buildBudgetsTab(BuildContext context, FinanceStore store) {
    final incomeBudgets = store.budgets.where((b) {
      final cat = store.getCategory(b.categoryId);
      return cat != null && cat.type == 'income';
    }).toList()..sort((a, b) => b.limit.compareTo(a.limit));

    final spentByCat = store.monthSpentByCategory();
    final earnedByCat = store.monthEarnedByCategory();
    // Expense categories with spending this month but no budget (plan 0), as on the website.
    final budgetCatIds = store.budgets.map((b) => b.categoryId).toSet();
    final factRows = spentByCat.entries
        .where((e) => e.value > 0 && !budgetCatIds.contains(e.key) && store.getCategory(e.key)?.type != 'income')
        .map((e) => Budget(id: 'fact_${e.key}', categoryId: e.key, limit: 0, spent: e.value))
        .toList()
      ..sort((a, b) => b.spent.compareTo(a.spent));

    final expenseBudgets = [
      ...store.budgets.where((b) {
        final cat = store.getCategory(b.categoryId);
        return cat == null || cat.type != 'income';
      }),
      ...factRows,
    ]..sort((a, b) => b.limit != a.limit ? b.limit.compareTo(a.limit) : b.spent.compareTo(a.spent));

    final incomePlanned = incomeBudgets.fold(0.0, (s, b) => s + b.limit);
    final expensePlanned = expenseBudgets.fold(0.0, (s, b) => s + b.limit);

    return RefreshIndicator(
      onRefresh: () => store.fetchAllData(),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (store.budgets.isEmpty && factRows.isEmpty) ...[
              const SizedBox(height: 48),
              Center(
                child: Column(
                  children: [
                    Icon(Icons.account_balance_wallet_outlined, size: 56, color: AppColors.textSecondaryFor(context).withValues(alpha: 0.4)),
                    const SizedBox(height: 16),
                    Text(context.tr('budget.empty_title'), style: Theme.of(context).textTheme.bodyLarge!.copyWith(fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
                    const SizedBox(height: 8),
                    Text(context.tr('budget.empty_subtitle'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: AppColors.textSecondaryFor(context))),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddBudgetScreen())),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(context.tr('budget.empty_button')),
                    ),
                  ],
                ),
              ),
            ],
            if (incomeBudgets.isNotEmpty || expenseBudgets.isNotEmpty) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.account_balance_wallet, color: AppColors.primary, size: 20),
                      const SizedBox(width: 8),
                      Text(context.tr('budget.monthly_summary'), style: Theme.of(context).textTheme.bodyLarge!.copyWith(fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (incomeBudgets.isNotEmpty) ...[
                    Text(context.tr('budget.income'), style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w600, color: AppColors.income)),
                    const SizedBox(height: 4),
                    _summaryRow(context, 'budget.planned', store.fmt(incomePlanned)),
                    _summaryRow(context, 'budget.received', store.fmt(store.monthIncome), AppColors.success),
                    _summaryRow(context, 'budget.remaining', store.fmt(store.monthIncome - incomePlanned), (store.monthIncome - incomePlanned) >= 0 ? AppColors.success : AppColors.expense),
                    if (expenseBudgets.isNotEmpty) const SizedBox(height: 12),
                  ],
                  if (expenseBudgets.isNotEmpty) ...[
                    Text(context.tr('budget.expense'), style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w600, color: AppColors.expense)),
                    const SizedBox(height: 4),
                    _summaryRow(context, 'budget.planned', store.fmt(expensePlanned)),
                    _summaryRow(context, 'budget.spent_total', store.fmt(store.monthExpense), store.monthExpense > expensePlanned ? AppColors.expense : null),
                    _summaryRow(context, 'budget.remaining', store.fmt(expensePlanned - store.monthExpense), (expensePlanned - store.monthExpense) >= 0 ? AppColors.success : AppColors.expense),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (incomeBudgets.isNotEmpty || expenseBudgets.isNotEmpty) ...[
            _profitItem(context, store, incomePlanned, expensePlanned),
            const SizedBox(height: 8),
          ],
          if (incomeBudgets.isNotEmpty) ...[
            Text(context.tr('budget.income'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.income)),
            const SizedBox(height: 8),
            ...incomeBudgets.map((b) => _budgetItem(context, b, store, earnedByCat)),
            const SizedBox(height: 12),
          ],

          if (expenseBudgets.isNotEmpty) ...[
            Text(context.tr('budget.expense'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.expense)),
            const SizedBox(height: 8),
            ...expenseBudgets.map((b) => _budgetItem(context, b, store, spentByCat)),
          ],
          const SizedBox(height: 24),
        ],
      ),
    ),
    );
  }

  Widget _summaryRow(BuildContext context, String labelKey, String value, [Color? color]) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(context.tr(labelKey), style: Theme.of(context).textTheme.bodySmall!.copyWith(color: AppColors.textSecondaryFor(context)))),
          Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: color ?? AppColors.textFor(context))),
        ],
      ),
    );
  }

  Widget _profitItem(BuildContext context, FinanceStore store, double incomePlanned, double expensePlanned) {
    final plan = incomePlanned - expensePlanned;
    final fact = store.monthIncome - store.monthExpense;
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final daysPassed = now.day.clamp(1, daysInMonth);
    final forecast = daysPassed > 0 ? fact / daysPassed * daysInMonth : fact;
    final donePct = plan > 0 ? fact / plan * 100 : (fact > 0 ? 100.0 : 0.0);
    final forecastPct = plan > 0 ? forecast / plan * 100 : (fact > 0 ? 100.0 : 0.0);
    final color = forecastPct < 70
        ? AppColors.expense
        : forecastPct < 90
            ? AppColors.warning
            : AppColors.success;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.trending_up,
                  size: 18, color: fact >= 0 ? AppColors.income : AppColors.expense),
              const SizedBox(width: 8),
              Expanded(
                child: Text(context.tr('budget.profit'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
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
              Expanded(
                child: Text(context.tr('budget.forecast'),
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall!
                        .copyWith(color: AppColors.textSecondaryFor(context))),
              ),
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

  Widget _budgetItem(BuildContext context, Budget b, FinanceStore store, Map<String, double> amountByCat) {
    final cat = store.getCategory(b.categoryId);
    final actual = amountByCat[b.categoryId] ?? 0;
    final bWithSpent = b.copyWith(spent: actual);
    final forecastPct = getBudgetForecastPercent(bWithSpent);
    final color = budgetForecastColor(forecastPct);
    final spentPct = b.limit > 0 ? (actual / b.limit * 100) : 0.0;
    final isFact = b.id.startsWith('fact_');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: () {
          if (isFact) {
            Navigator.push(context, MaterialPageRoute(builder: (_) => AddBudgetScreen(categoryId: b.categoryId)));
          } else {
            _editBudgetDialog(context, b, store);
          }
        },
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (cat != null) ...[
                    Icon(categoryIconFor(cat, allCategories: store.categories), size: 18, color: cat.type == 'income' ? AppColors.income : AppColors.expense),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(b.name ?? tCat(context, cat?.name ?? ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(width: 8),
                  Text('${store.fmt(actual)} / ${store.fmt(b.limit)}', maxLines: 1, softWrap: false, style: TextStyle(fontSize: 14, color: AppColors.textSecondaryFor(context))),
                  const SizedBox(width: 8),
                  if (!isFact) GestureDetector(
                    onTap: () {
                      showDialog(
                        context: context,
                        barrierDismissible: false,
                        builder: (ctx) => AlertDialog(
                          title: Text(context.tr('budget.confirm_delete')),
                          content: Text(b.name ?? tCat(context, cat?.name ?? '')),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.tr('budget.cancel'))),
                            TextButton(
                              onPressed: () {
                                store.deleteBudget(b.id);
                                Navigator.pop(ctx);
                              },
                              child: Text(context.tr('budget.delete'), style: TextStyle(color: AppColors.danger)),
                            ),
                          ],
                        ),
                      );
                    },
                    child: Icon(Icons.delete_outline, size: 18, color: AppColors.textSecondaryFor(context)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ProgressBar(percent: spentPct, color: color),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: Text(context.tr('budget.forecast'), style: Theme.of(context).textTheme.labelSmall!.copyWith(color: AppColors.textSecondaryFor(context)))),
                  Text('${forecastPct.round()}%', style: Theme.of(context).textTheme.labelSmall!.copyWith(color: color, fontWeight: FontWeight.w600)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGoalsTab(BuildContext context, FinanceStore store) {
    return RefreshIndicator(
      onRefresh: () => store.fetchAllData(),
      child: SingleChildScrollView(
        child: Column(
          children: [
            if (store.goals.isEmpty) ...[
              const SizedBox(height: 48),
              Center(
                child: Column(
                  children: [
                    Icon(Icons.flag_outlined, size: 56, color: AppColors.textSecondaryFor(context).withValues(alpha: 0.4)),
                    const SizedBox(height: 16),
                    Text(context.tr('goals.empty_title'), style: Theme.of(context).textTheme.bodyLarge!.copyWith(fontWeight: FontWeight.w600, color: AppColors.textFor(context))),
                    const SizedBox(height: 8),
                    Text(context.tr('goals.empty_subtitle'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: AppColors.textSecondaryFor(context))),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddGoalScreen())),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(context.tr('goals.empty_button')),
                    ),
                  ],
                ),
              ),
            ],
            ...store.goals.map((g) {
            final balances = {for (final a in store.accounts) a.id: store.accountActualBalance(a)};
            final bal = g.balanceFrom(balances);
            final achieved = g.achieved(balances);
            final percent = achieved ? 100.0 : (g.targetAmount > 0 ? (bal / g.targetAmount * 100) : 0.0);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddGoalScreen(goalId: g.id))),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(_goalIcon(g.icon), color: parseColor(g.color), size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(g.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                                if (achieved)
                                  Text(context.tr('goals.achieved'), style: Theme.of(context).textTheme.bodySmall!.copyWith(color: AppColors.success, fontWeight: FontWeight.w600))
                                else
                                  Text('${store.fmt(bal)} / ${store.fmt(g.targetAmount)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: AppColors.textSecondaryFor(context))),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.delete_outline, size: 18, color: AppColors.danger),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                            onPressed: () => _confirmDelete(context, g, store),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ProgressBar(percent: achieved ? 100 : percent, color: achieved ? AppColors.success : parseColor(g.color)),
                      const SizedBox(height: 4),
                      Text(achieved ? '100%' : '${percent.round()}%', style: Theme.of(context).textTheme.labelSmall!.copyWith(color: AppColors.textSecondaryFor(context))),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 24),
        ],
      ),
    ),
    );
  }

  IconData _goalIcon(String name) {
    const map = {'shield': Icons.shield, 'beach_access': Icons.beach_access, 'laptop': Icons.laptop, 'star': Icons.star};
    return map[name] ?? Icons.star;
  }



  void _confirmDelete(BuildContext context, Goal goal, FinanceStore store) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('goals.delete_title')),
        content: Text(context.tr('goals.delete_confirm', namedArgs: {'title': goal.title})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.tr('goals.cancel'))),
          TextButton(
            onPressed: () {
              store.deleteGoal(goal.id);
              Navigator.pop(ctx);
            },
            child: Text(context.tr('goals.delete'), style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
  }

  void _showAddChoice(BuildContext context) {
    final businessMode = context.read<BusinessMode>().enabled;
    if (businessMode) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const AddBudgetScreen()));
      return;
    }
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.account_balance_wallet, color: AppColors.primary),
              title: Text(context.tr('budget.add_budget')),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const AddBudgetScreen()));
              },
            ),
            ListTile(
              leading: Icon(Icons.flag, color: AppColors.primary),
              title: Text(context.tr('goals.add_goal')),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const AddGoalScreen()));
              },
            ),
          ],
        ),
      ),
    );
  }

  void _editBudgetDialog(BuildContext context, Budget b, FinanceStore store) {
    final limitCtrl = TextEditingController(text: b.limit.toStringAsFixed(2));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('budget.edit')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(b.name ?? store.getCategory(b.categoryId)?.name ?? '', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            TextField(
              controller: limitCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandsSeparatorFormatter()],
              decoration: InputDecoration(labelText: context.tr('budget.limit_label')),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.tr('budget.cancel'))),
          TextButton(
            onPressed: () async {
              final newLimit = double.tryParse(limitCtrl.text.replaceAll(' ', '').replaceAll(',', '.')) ?? 0;
              if (newLimit <= 0) return;
              await store.updateBudget(b.copyWith(limit: newLimit));
              if (!ctx.mounted) return;
              if (store.error != null) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(store.error!), backgroundColor: AppColors.danger));
                return;
              }
              Navigator.pop(ctx);
            },
            child: Text(context.tr('budget.save')),
          ),
        ],
      ),
    );
  }
}
