import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../components/common/app_button.dart';
import '../../components/common/app_input.dart';
import '../../components/common/screen_scaffold.dart';
import '../../models/account.dart';
import '../../services/currency_rate_service.dart';
import '../../store/finance_store.dart';
import '../../theme/theme.dart';
import '../../utils/currency_utils.dart';
import '../../utils/account_utils.dart';
import '../../utils/format.dart';

class AddAccountScreen extends StatefulWidget {
  final String? accountId;
  const AddAccountScreen({super.key, this.accountId});

  @override
  State<AddAccountScreen> createState() => _AddAccountScreenState();
}

class _AddAccountScreenState extends State<AddAccountScreen> {
  final _nameCtrl = TextEditingController();
  final _balanceCtrl = TextEditingController();
  String _type = 'cash';
  String _currencyId = '1';
  int _state = 0;
  bool _isFavorite = false;

  final _descriptionCtrl = TextEditingController();
  final _annualRateCtrl = TextEditingController();
  final _creditLimitCtrl = TextEditingController();
  final _commissionOneCtrl = TextEditingController();
  final _commissionMonthlyCtrl = TextEditingController();
  final _openDateCtrl = TextEditingController();
  String _paymentType = 'annuity';
  int _paymentDay = 1;

  bool get _isCreditType => _type == 'credit' || _type == 'credit_card' || _type == 'loan_received';
  bool get _isDepositType => _type == 'deposit' || _type == 'insurance_savings' || _type == 'savings_plan' || _type == 'npf' || _type == 'pension';
  bool get _isDebitCard => _type == 'card';
  bool get _isEditing => widget.accountId != null;
  bool _loaded = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isEditing && !_loaded) {
      _loaded = true;
      final store = context.read<FinanceStore>();
      final allowed = store.allowedCurrencyCodes;
      if (!_isEditing && allowed.isNotEmpty) {
        final firstCode = allowed.first;
        final found = store.currencies.where((c) {
          final id = c['id']?.toString() ?? '';
          return (currencyIdToCode[id] ?? c['symbol']?.toString() ?? '') == firstCode;
        }).firstOrNull;
        _currencyId = found?['id']?.toString() ?? currencyCodeToId[firstCode] ?? firstCode;
      }
      final acc = store.accounts.where((a) => a.id == widget.accountId).firstOrNull;
      if (acc != null) {
        _nameCtrl.text = acc.name;
        _balanceCtrl.text = acc.initBalance.toStringAsFixed(0);
        _type = acc.type;
        _currencyId = acc.currencyId ?? '1';
        _isFavorite = acc.isFavorite;
        _state = acc.isArchived ? 2 : (acc.isFavorite ? 1 : 0);
        _descriptionCtrl.text = acc.description ?? '';
        _annualRateCtrl.text = acc.annualRate?.toStringAsFixed(2) ?? '0.00';
        _creditLimitCtrl.text = acc.creditLimit?.toStringAsFixed(2) ?? '';
        _commissionOneCtrl.text = acc.commissionOneTime?.toStringAsFixed(2) ?? '0.00';
        _commissionMonthlyCtrl.text = acc.commissionMonthly?.toStringAsFixed(2) ?? '0.00';
        _paymentType = acc.paymentType ?? 'annuity';
        _paymentDay = acc.paymentDay ?? 1;
        _openDateCtrl.text = acc.openDate ?? '';
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balanceCtrl.dispose();
    _descriptionCtrl.dispose();
    _annualRateCtrl.dispose();
    _creditLimitCtrl.dispose();
    _commissionOneCtrl.dispose();
    _commissionMonthlyCtrl.dispose();
    _openDateCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
    final store = context.read<FinanceStore>();
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    var balance = double.tryParse(_balanceCtrl.text.replaceAll(',', '.')) ?? 0;
    if (_isCreditType) balance = -balance.abs();

    String createdAt = '';
    double initBalance = balance;

    if (_isEditing) {
      final existing = store.accounts.where((a) => a.id == widget.accountId).firstOrNull;
      if (existing != null) {
        createdAt = existing.createdAt;
        double opsDelta = 0;
        for (final op in store.operations.where((o) => !o.isDeleted)) {
          if (op.type == 'expense' && op.accountId == existing.id) {
            opsDelta -= op.amount;
          } else if (op.type == 'income' && op.accountId == existing.id) {
            opsDelta += op.amount;
          } else if (op.type == 'transfer') {
            if (op.accountId == existing.id) opsDelta -= op.amount;
            if (op.toAccountId == existing.id) {
              if (op.transferAmount != null && op.transferAmount! > 0) {
                opsDelta += op.transferAmount!;
              } else {
                final src = store.getAccount(op.accountId);
                if (src != null && src.currency != existing.currency) {
                  opsDelta += CurrencyRateService.convert(op.amount, src.currency, existing.currency, store.rates);
                } else {
                  opsDelta += op.amount;
                }
              }
            }
          }
        }
        balance = initBalance + opsDelta;
      }
    }

    final now = formatApiDateTime();
    final account = Account(
      id: _isEditing ? widget.accountId! : DateTime.now().microsecondsSinceEpoch.toRadixString(36),
      name: name,
      balance: balance,
      type: _type,
      currency: currencyIdToCode[_currencyId] ?? 'RUB',
      currencyId: _currencyId,
      icon: _iconForType(_type),
      color: _colorForType(_type),
      initBalance: initBalance,
      createdAt: createdAt.isNotEmpty ? createdAt : now,
      updatedAt: now,
      isArchived: _state == 2,
      isFavorite: _state == 1,
      description: _descriptionCtrl.text.trim().isEmpty ? null : _descriptionCtrl.text.trim(),
      annualRate: (_isCreditType || _isDepositType) && _annualRateCtrl.text.isNotEmpty
          ? double.tryParse(_annualRateCtrl.text.replaceAll(',', '.'))
          : null,
      paymentType: _isCreditType ? _paymentType : null,
      creditLimit: _isCreditType && _creditLimitCtrl.text.isNotEmpty
          ? double.tryParse(_creditLimitCtrl.text.replaceAll(',', '.'))
          : null,
      paymentDay: _isCreditType ? _paymentDay : null,
      commissionOneTime: _isCreditType && _commissionOneCtrl.text.isNotEmpty
          ? double.tryParse(_commissionOneCtrl.text.replaceAll(',', '.'))
          : null,
      commissionMonthly: _isCreditType && _commissionMonthlyCtrl.text.isNotEmpty
          ? double.tryParse(_commissionMonthlyCtrl.text.replaceAll(',', '.'))
          : null,
      openDate: (_isDepositType || _isDebitCard) && _openDateCtrl.text.isNotEmpty
          ? _openDateCtrl.text.trim()
          : null,
    );

    String? savedId = account.id;
    if (_isEditing) {
      await store.updateAccount(account, state: _state.toString());
    } else {
      savedId = await store.addAccount(account, state: _state.toString()) ?? account.id;
    }
    if (store.error == null) {
      store.updateAccountFavorite(savedId, _isFavorite);
    }
    if (!mounted) return;
    if (store.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(store.error!), backgroundColor: AppColors.danger),
      );
      return;
    }
    Navigator.pop(context, _isEditing ? widget.accountId : savedId);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _iconForType(String type) {
    switch (type) {
      case 'card': case 'credit_card': return 'credit_card';
      case 'credit': case 'loan_received': return 'credit_card';
      case 'loan_given': return 'payments';
      case 'deposit': case 'savings_plan': case 'insurance_savings':
      case 'npf': case 'pension': return 'savings';
      case 'electronic': return 'wallet';
      case 'bank_account': return 'account_balance';
      case 'broker': case 'stocks': case 'bonds':
      case 'other_securities': case 'pif': case 'ofbu':
      case 'fund': case 'pamm': case 'oms': return 'account_balance';
      case 'real_estate': case 'car': case 'motorcycle':
      case 'water_transport': case 'air_transport':
      case 'art': case 'business': case 'other_property': return 'account_balance';
      case 'bonus_card': return 'card_giftcard';
      default: return 'cash';
    }
  }

  String _colorForType(String type) {
    switch (type) {
      case 'card': case 'credit_card': return '#FFD700';
      case 'credit': case 'loan_received': return '#EF4444';
      case 'loan_given': return '#16A34A';
      case 'deposit': case 'savings_plan':
      case 'insurance_savings': case 'npf': case 'pension': return '#FF9800';
      case 'electronic': return '#00BCD4';
      case 'bank_account': return '#F59E0B';
      case 'broker': case 'stocks': case 'bonds':
      case 'other_securities': case 'pif': case 'ofbu':
      case 'fund': case 'pamm': case 'oms': return '#7C3AED';
      case 'real_estate': case 'car': case 'motorcycle':
      case 'water_transport': case 'air_transport':
      case 'art': case 'business': case 'other_property': return '#795548';
      case 'bonus_card': return '#E91E63';
      default: return '#16A34A';
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<FinanceStore>();
    
    return ScreenScaffold(
      title: _isEditing ? context.tr('accounts.edit') : context.tr('accounts.new'),
      child: ListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          AppInput(label: context.tr('accounts.name'), controller: _nameCtrl),
          const SizedBox(height: 16),
          AppInput(label: _isCreditType ? context.tr('accounts.debt_amount') : context.tr('accounts.initial_balance'), controller: _balanceCtrl, keyboardType: TextInputType.number),
          const SizedBox(height: 16),
          Text(context.tr('accounts.type'), style: TextStyle(fontSize: 14, color: AppColors.textSecondaryFor(context))),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _type,
            decoration: InputDecoration(
              filled: true, fillColor: AppColors.cardFor(context),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            menuMaxHeight: 400,
            items: accountTypeLabels.entries.map((e) => DropdownMenuItem(
              value: _typeKeyFromId(e.key),
              child: Text(context.tr(e.value)),
            )).toList(),
            onChanged: (v) => setState(() => _type = v!),
          ),
          const SizedBox(height: 16),
          Text(context.tr('accounts.currency'), style: TextStyle(fontSize: 14, color: AppColors.textSecondaryFor(context))),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => _pickCurrency(context, store),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.cardFor(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderFor(context)),
              ),
              child: Row(
                children: [
                  Expanded(child: Text(_currencyLabel(context, store), style: TextStyle(fontSize: 16, color: AppColors.textFor(context)))),
                  Icon(Icons.unfold_more, size: 20, color: AppColors.textSecondaryFor(context)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            isExpanded: true,
            initialValue: _state,
            decoration: InputDecoration(
              labelText: context.tr('accounts.state'),
              filled: true, fillColor: AppColors.cardFor(context),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            items: [
              DropdownMenuItem(value: 0, child: Text(context.tr('accounts.state.active'))),
              DropdownMenuItem(value: 1, child: Text(context.tr('accounts.favorite'))),
              DropdownMenuItem(value: 2, child: Text(context.tr('accounts.state.hidden'))),
            ],
            onChanged: (v) => setState(() => _state = v!),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            title: Text(context.tr('accounts.favorite')),
            value: _isFavorite,
            onChanged: (v) => setState(() => _isFavorite = v),
            contentPadding: EdgeInsets.zero,
            activeTrackColor: AppColors.primary,
          ),
          const SizedBox(height: 16),
          AppInput(
            label: context.tr('accounts.description'),
            controller: _descriptionCtrl,
            maxLines: 3,
          ),
          if (_isCreditType) ...[
            const SizedBox(height: 16),
            _sectionHeader(context, context.tr('accounts.credit')),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppInput(
                    label: context.tr('accounts.annual_rate'),
                    controller: _annualRateCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildPaymentTypeDropdown(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppInput(
                    label: context.tr('accounts.credit_limit'),
                    controller: _creditLimitCtrl,
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: _paymentDay,
                    decoration: InputDecoration(
                      labelText: context.tr('accounts.payment_day'),
                      filled: true, fillColor: AppColors.cardFor(context),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    ),
                    items: List.generate(31, (i) => DropdownMenuItem(value: i + 1, child: Text('${i + 1}'))),
                    onChanged: (v) => setState(() => _paymentDay = v!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppInput(
                    label: context.tr('accounts.commission_one_time'),
                    controller: _commissionOneCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppInput(
                    label: context.tr('accounts.commission_monthly'),
                    controller: _commissionMonthlyCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ],
            ),
          ],
          if (_isDepositType) ...[
            const SizedBox(height: 16),
            _sectionHeader(context, context.tr('accounts.annual_rate')),
            const SizedBox(height: 12),
            AppInput(
              label: context.tr('accounts.annual_rate'),
              controller: _annualRateCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 12),
            AppInput(
              label: context.tr('accounts.open_date'),
              controller: _openDateCtrl,
              hint: context.tr('accounts.open_date_hint'),
              readOnly: true,
              onTap: () => _pickOpenDate(context),
            ),
          ],
          if (_isDebitCard) ...[
            const SizedBox(height: 16),
            AppInput(
              label: context.tr('accounts.open_date'),
              controller: _openDateCtrl,
              hint: context.tr('accounts.open_date_hint'),
              readOnly: true,
              onTap: () => _pickOpenDate(context),
            ),
          ],
          const SizedBox(height: 24),
          AppButton(title: context.tr('accounts.save'), onPressed: _save, loading: _saving),
          if (_isEditing) ...[
            const SizedBox(height: 8),
            AppButton(
              title: context.tr('accounts.delete'),
              onPressed: () => _delete(context),
              variant: 'danger',
            ),
          ],
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String text) {
    return Text(text, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textFor(context)));
  }

  Widget _buildPaymentTypeDropdown(BuildContext context) {
    return DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: _paymentType,
      decoration: InputDecoration(
        labelText: context.tr('accounts.payment_type'),
        filled: true, fillColor: AppColors.cardFor(context),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      items: [
        DropdownMenuItem(value: 'annuity', child: Text(context.tr('accounts.payment_type.annuity'))),
        DropdownMenuItem(value: 'differentiated', child: Text(context.tr('accounts.payment_type.differentiated'))),
      ],
      onChanged: (v) => setState(() => _paymentType = v!),
    );
  }

  String _currencyLabel(BuildContext context, FinanceStore store) {
    final currencies = store.currencies;
    final cur = currencies.where((c) => c['id']?.toString() == _currencyId).firstOrNull;
    if (cur != null) {
      final code = currencyIdToCode[_currencyId] ?? cur['symbol']?.toString() ?? _currencyId;
      return '$code — ${cur['name'] ?? code}';
    }
    return currencyIdToCode[_currencyId] ?? _currencyId;
  }

  void _pickCurrency(BuildContext context, FinanceStore store) {
    final allowed = store.allowedCurrencyCodes.toSet();
    final currencies = store.currencies.where((c) {
      final id = c['id']?.toString() ?? '';
      final code = currencyIdToCode[id] ?? c['symbol']?.toString() ?? '';
      return allowed.contains(code);
    }).toList();
    // Include a currency of the account being edited even if not in the list.
    final currentCode = currencyIdToCode[_currencyId] ?? store.currencies.where((c) => c['id']?.toString() == _currencyId).map((c) => c['symbol']?.toString() ?? '').firstOrNull ?? '';
    if (currentCode.isNotEmpty && !currencies.any((c) => (currencyIdToCode[c['id']?.toString()] ?? c['symbol']?.toString() ?? '') == currentCode)) {
      final current = store.currencies.where((c) => c['id']?.toString() == _currencyId).toList();
      currencies.addAll(current);
    }
    String search = '';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = search.isEmpty
              ? currencies
              : currencies.where((c) {
                  final q = search.toLowerCase();
                  final code = (currencyIdToCode[c['id']?.toString()] ?? c['symbol']?.toString() ?? '').toLowerCase();
                  final name = (c['name']?.toString() ?? '').toLowerCase();
                  return code.contains(q) || name.contains(q);
                }).toList();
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
                    decoration: InputDecoration(
                      hintText: context.tr('common.search'),
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    onChanged: (v) => setSheetState(() => search = v),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final c = filtered[i];
                      final id = c['id']?.toString() ?? '1';
                      final code = currencyIdToCode[id] ?? c['symbol']?.toString() ?? id;
                      final sym = currencySymbol(code);
                      final hasRealSymbol = sym != code;
                      final name = c['name']?.toString() ?? code;
                      return ListTile(
                        selected: _currencyId == id,
                        selectedTileColor: AppColors.primaryLightFor(context),
                        leading: hasRealSymbol
                            ? Text(sym, style: const TextStyle(fontSize: 20))
                            : null,
                        title: Text(code, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(name, style: Theme.of(context).textTheme.bodySmall),
                        trailing: _currencyId == id ? Icon(Icons.check, color: AppColors.primary) : null,
                        onTap: () {
                          setState(() => _currencyId = id);
                          Navigator.pop(ctx);
                        },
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


  void _delete(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('accounts.confirm_delete')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.tr('accounts.cancel'))),
          TextButton(
            onPressed: () {
              context.read<FinanceStore>().deleteAccount(widget.accountId!);
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: Text(context.tr('accounts.delete'), style: TextStyle(color: AppColors.expense)),
          ),
        ],
      ),
    );
  }

  Future<void> _pickOpenDate(BuildContext context) async {
    final initial = DateTime.tryParse(_openDateCtrl.text) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1990),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _openDateCtrl.text =
          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
    }
  }
}

String _typeKeyFromId(int id) => accountTypeFromId(id);
