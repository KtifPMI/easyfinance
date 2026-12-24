import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../components/common/app_card.dart';
import '../../components/common/app_logo.dart';
import '../../components/common/screen_scaffold.dart';
import '../../services/csv_export_service.dart';
import '../../services/api_client.dart';
import '../../store/finance_store.dart';
import '../../business/business_mode.dart';
import '../../store/locale_store.dart';
import '../../store/planned_payment_store.dart';
import '../../store/theme_store.dart';
import '../../theme/theme.dart';
import '../../utils/format.dart';
import '../../utils/currency_utils.dart';
import '../auth/pin_screen.dart';
import 'home_modules_settings_screen.dart';
import 'support_screen.dart';


class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _appVersion = '';
  bool _pinEnabled = false;
  bool _kopeksEnabled = false;
  bool _kopeksInOpsEnabled = false;
  bool _kopeksInReportsEnabled = false;
  bool _postOpAnalysisEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadVersion();
    _loadPinStatus();
    _loadKopeksStatus();
    _loadPostOpAnalysis();
  }

  Future<void> _loadVersion() async {
    final info = await PackageInfo.fromPlatform();
    if (mounted) setState(() => _appVersion = info.version);
  }

  Future<void> _loadPinStatus() async {
    final has = await context.read<FinanceStore>().authService.hasPin();
    if (mounted) setState(() => _pinEnabled = has);
  }

  Future<void> _loadKopeksStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final val = prefs.getBool('easyfinance_show_kopeks') ?? true;
    final opsVal = prefs.getBool('easyfinance_show_kopeks_ops') ?? true;
    final reportsVal = prefs.getBool('easyfinance_show_kopeks_reports') ?? true;
    showKopeks = val;
    showKopeksInOps = opsVal;
    showKopeksInReports = reportsVal;
    if (mounted) setState(() {
      _kopeksEnabled = val;
      _kopeksInOpsEnabled = opsVal;
      _kopeksInReportsEnabled = reportsVal;
    });
  }

  Future<void> _loadPostOpAnalysis() async {
    final prefs = await SharedPreferences.getInstance();
    final val = prefs.getBool('show_post_op_analysis') ?? true;
    if (mounted) setState(() => _postOpAnalysisEnabled = val);
  }

  @override
  Widget build(BuildContext context) {
    final isMultiUser = context.watch<BusinessMode>().isMultiUser;
    return ScreenScaffold(
      title: context.tr('settings.title'),
      showLogo: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isMultiUser)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 18, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(context.tr('business.team.settings_limit_v2'),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondaryFor(context))),
                    ),
                  ],
                ),
              ),
            ),
          if (!isMultiUser) _profileSection(context),
          if (!isMultiUser) const SizedBox(height: 8),
          Text(context.tr('settings.app_section'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textSecondaryFor(context))),
          const SizedBox(height: 8),
          _langItem(context),
          _darkModeItem(context),
          _pinItem(context),
          _amountFormatItem(context),
          if (!isMultiUser) _myCurrenciesItem(context),
          _postOpAnalysisItem(context),
          _startScreenItem(context),
          _infoItem(context.tr('settings.about'), 'v$_appVersion'),
          _exportItem(context),
          if (!isMultiUser) _homeScreenItem(context),
          _supportItem(context),
          _divider(),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: InkWell(
                onTap: () async {
                  final store = context.read<FinanceStore>();
                  await context.read<PlannedPaymentStore>().clear();
                  await store.logout();
                  if (context.mounted) Navigator.pushNamedAndRemoveUntil(context, '/login', (r) => false);
                },
                child: Row(
                  children: [
                    Icon(Icons.logout, color: AppColors.expense, size: 20),
                    const SizedBox(width: 12),
                    Text(context.tr('settings.logout'), style: TextStyle(fontSize: 16, color: AppColors.expense)),
                  ],
                ),
              ),
            ),
          ),
          if (!isMultiUser) _deleteAccountItem(context),
          const SizedBox(height: 32),
          const Center(child: AppLogo(height: 32)),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _infoItem(String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: TextStyle(fontSize: 16, color: AppColors.textFor(context))),
            Text(value, style: TextStyle(fontSize: 14, color: AppColors.textSecondaryFor(context))),
          ],
        ),
      ),
    );
  }

  Widget _langItem(BuildContext context) {
    final currentLocale = context.locale.languageCode;
    final label = context.tr('settings.language_$currentLocale');
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: InkWell(
          onTap: () => _showLangDialog(context),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Text(context.tr('settings.language'), style: TextStyle(fontSize: 16, color: AppColors.textFor(context)))),
              Text(label, style: TextStyle(fontSize: 14, color: AppColors.textSecondaryFor(context))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _darkModeItem(BuildContext context) {
    final themeStore = context.watch<ThemeStore>();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(context.tr('settings.dark_mode'), style: TextStyle(fontSize: 16, color: AppColors.textFor(context)))),
            Switch(
              value: themeStore.isDark,
              onChanged: (_) => themeStore.toggle(),
              activeThumbColor: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _pinItem(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(context.tr('settings.pin_code'), style: TextStyle(fontSize: 16, color: AppColors.textFor(context)))),
            Switch(
              value: _pinEnabled,
              onChanged: (v) async {
                if (!context.mounted) return;
                if (v) {
                  final result = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const PinScreen()));
                  if (mounted) setState(() => _pinEnabled = result == true);
                } else {
                  await context.read<FinanceStore>().authService.clearPin();
                  if (mounted) setState(() => _pinEnabled = false);
                }
              },
              activeThumbColor: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _amountFormatItem(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('settings.amount_format'), style: TextStyle(fontSize: 16, color: AppColors.textFor(context))),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text(context.tr('settings.show_kopeks'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textFor(context)))),
                Switch(
                  value: _kopeksEnabled,
                  onChanged: (v) async {
                    final store = context.read<FinanceStore>();
                    final prefs = await SharedPreferences.getInstance();
                    if (v) {
                      await prefs.setBool('easyfinance_show_kopeks', true);
                      await prefs.setBool('easyfinance_show_kopeks_ops', true);
                      await prefs.setBool('easyfinance_show_kopeks_reports', true);
                      showKopeks = true;
                      showKopeksInOps = true;
                      showKopeksInReports = true;
                      store.showKopeks = true;
                      store.showKopeksInOps = true;
                      store.showKopeksInReports = true;
                      bindFormatSettings(true, true, true);
                      if (mounted) setState(() {
                        _kopeksEnabled = true;
                        _kopeksInOpsEnabled = true;
                        _kopeksInReportsEnabled = true;
                      });
                    } else {
                      await prefs.setBool('easyfinance_show_kopeks', false);
                      await prefs.setBool('easyfinance_show_kopeks_reports', false);
                      showKopeks = false;
                      showKopeksInReports = false;
                      store.showKopeks = false;
                      store.showKopeksInReports = false;
                      bindFormatSettings(false, store.showKopeksInOps, false);
                      if (mounted) setState(() { _kopeksEnabled = false; _kopeksInReportsEnabled = false; });
                    }
                    if (context.mounted) store.refresh();
                  },
                  activeThumbColor: AppColors.primary,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text(context.tr('settings.show_kopeks_ops'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textFor(context)))),
                Switch(
                  value: _kopeksInOpsEnabled,
                  onChanged: (v) async {
                    final store = context.read<FinanceStore>();
                    final prefs = await SharedPreferences.getInstance();
                    if (v) {
                      await prefs.setBool('easyfinance_show_kopeks_ops', true);
                      showKopeksInOps = true;
                      store.showKopeksInOps = true;
                      bindFormatSettings(store.showKopeks, true, store.showKopeksInReports);
                      if (mounted) setState(() => _kopeksInOpsEnabled = true);
                    } else {
                      await prefs.setBool('easyfinance_show_kopeks_ops', false);
                      showKopeksInOps = false;
                      store.showKopeksInOps = false;
                      bindFormatSettings(store.showKopeks, false, store.showKopeksInReports);
                      if (mounted) setState(() => _kopeksInOpsEnabled = false);
                    }
                    if (context.mounted) store.refresh();
                  },
                  activeThumbColor: AppColors.primary,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text(context.tr('settings.show_kopeks_reports'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textFor(context)))),
                Switch(
                  value: _kopeksInReportsEnabled,
                  onChanged: (v) async {
                    final store = context.read<FinanceStore>();
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('easyfinance_show_kopeks_reports', v);
                    showKopeksInReports = v;
                    store.showKopeksInReports = v;
                    bindFormatSettings(store.showKopeks, store.showKopeksInOps, v);
                    if (mounted) setState(() => _kopeksInReportsEnabled = v);
                    if (context.mounted) store.refresh();
                  },
                  activeThumbColor: AppColors.primary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _myCurrenciesItem(BuildContext context) {
    final store = context.watch<FinanceStore>();
    final codes = store.allowedCurrencyCodes.toList()..sort();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: InkWell(
          onTap: () => _showMyCurrenciesPicker(context, store),
          child: Row(
            children: [
              Icon(Icons.currency_exchange, size: 20, color: AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.tr('settings.my_currencies'), style: const TextStyle(fontSize: 16)),
                  const SizedBox(height: 2),
                  Text(codes.join(', '), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondaryFor(context))),
                ]),
              ),
              Icon(Icons.chevron_right, size: 20, color: AppColors.textSecondaryFor(context)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showMyCurrenciesPicker(BuildContext context, FinanceStore store) async {
    final all = <String>[
      for (final c in store.currencies)
        currencyIdToCode[c['id']?.toString()] ?? c['symbol']?.toString() ?? '',
      ...allCurrencyCodes,
    ].where((c) => RegExp(r'^[A-Z]{3}$').hasMatch(c)).toSet().toList()..sort();
    final selected = {...store.allowedCurrencyCodes};
    String search = '';
    final messenger = ScaffoldMessenger.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = search.isEmpty
                      ? all
                      : all.where((c) => c.toLowerCase().contains(search.toLowerCase()) || _currencyLabel(c, store).toLowerCase().contains(search.toLowerCase())).toList();
          return DraggableScrollableSheet(
            initialChildSize: 0.75,
            minChildSize: 0.4,
            maxChildSize: 0.95,
            expand: false,
            builder: (ctx, scrollCtrl) => Column(
              children: [
                const SizedBox(height: 8),
                Container(width: 36, height: 4, decoration: BoxDecoration(color: AppColors.borderFor(context), borderRadius: BorderRadius.circular(2))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(children: [
                    Expanded(child: Text(context.tr('settings.my_currencies'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700))),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: TextField(
                    decoration: InputDecoration(hintText: context.tr('common.search'), prefixIcon: const Icon(Icons.search, size: 20), isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                    onChanged: (v) => setSheetState(() => search = v),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final code = filtered[i];
                      final checked = selected.contains(code);
                      return CheckboxListTile(
                        value: checked,
                        title: Text(_currencyLabel(code, store), style: const TextStyle(fontSize: 15)),
                        secondary: Text(currencySymbol(code), style: const TextStyle(fontSize: 18)),
                        activeColor: AppColors.primary,
                        controlAffinity: ListTileControlAffinity.trailing,
                        onChanged: (v) {
                          setSheetState(() {
                            if (v == true) {
                              selected.add(code);
                            } else if (selected.length > 1) {
                              selected.remove(code);
                            }
                          });
                        },
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(
                    onPressed: () async {
                      if (selected.isEmpty) return;
                      try {
                        await store.setAllowedCurrencyCodes(selected.toList()..sort());
                        if (context.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        messenger.showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger));
                      }
                    },
                    child: Text(context.tr('common.save')),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _currencyLabel(String code, FinanceStore store) {
    final key = 'currency.${code.toLowerCase()}_name';
    var name = context.tr(key);
    if (name == key) {
      final cur = store.currencies.where((c) {
        final id = c['id']?.toString() ?? '';
        return (currencyIdToCode[id] ?? c['symbol']?.toString() ?? '') == code;
      }).firstOrNull;
      name = cur?['name']?.toString() ?? '';
    }
    if (name.isEmpty || name == code) return code;
    return '$code — $name';
  }
  Widget _postOpAnalysisItem(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(context.tr('settings.post_op_analysis'), style: TextStyle(fontSize: 16, color: AppColors.textFor(context)))),
            Switch(
              value: _postOpAnalysisEnabled,
              onChanged: (v) async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('show_post_op_analysis', v);
                if (mounted) setState(() => _postOpAnalysisEnabled = v);
              },
              activeThumbColor: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _startScreenItem(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: InkWell(
          onTap: () async {
            final prefs = await SharedPreferences.getInstance();
            final current = prefs.getString('easyfinance_start_screen') ?? 'main';
            if (!context.mounted) return;
            final result = await showDialog<String>(
              context: context,
              builder: (ctx) => SimpleDialog(
                title: Text(context.tr('settings.start_screen')),
                children: [
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, 'main'),
                    child: Row(children: [
                      Icon(Icons.home, size: 20, color: current == 'main' ? AppColors.primary : AppColors.textSecondary),
                      const SizedBox(width: 12),
                      Text(context.tr('settings.start_home')),
                    ]),
                  ),
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, 'addOperation'),
                    child: Row(children: [
                      Icon(Icons.add_circle_outline, size: 20, color: current == 'addOperation' ? AppColors.primary : AppColors.textSecondary),
                      const SizedBox(width: 12),
                      Text(context.tr('settings.start_operation')),
                    ]),
                  ),
                ],
              ),
            );
            if (result != null) await prefs.setString('easyfinance_start_screen', result);
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Text(context.tr('settings.start_screen'), style: TextStyle(fontSize: 16, color: AppColors.textFor(context)))),
              Icon(Icons.chevron_right, color: AppColors.textSecondaryFor(context)),
            ],
          ),
        ),
      ),
    );
  }

  void _showLangDialog(BuildContext context) {
    final current = context.locale.languageCode;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('settings.language')),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...['ru', 'en', 'es', 'it', 'fr', 'de', 'pt', 'tr'].map((code) => ListTile(
              title: Text(context.tr('settings.language_$code')),
              leading: Icon(Icons.check_circle, color: current == code ? AppColors.primary : Colors.transparent),
              onTap: () async {
                final locale = Locale(code);
                context.read<LocaleStore>().setLocale(locale);
                Navigator.pop(ctx);
                // setLocale перезагружает переводы асинхронно, поэтому ждём его
                // и только потом пересобираем демо-данные на новом языке.
                await context.setLocale(locale);
                    if (context.mounted) context.read<FinanceStore>().relocalizeDemoData();
                  },
                )),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _divider() => const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider(height: 1));

  Widget _profileSection(BuildContext context) {
    final store = context.watch<FinanceStore>();
    final user = store.currentUser;
    final name = user?.name ?? context.tr('profile.demo_user');
    final email = user?.email ?? 'demo@easyfinance.ru';
    final regDate = user?.registeredAt != null ? formatDateLong(user!.registeredAt!.toIso8601String()) : '—';
    final plan = context.tr(user?.tariffNameKey ?? 'profile.free');
    final syncLabel = user != null ? 'EasyFinance.ru' : context.tr('profile.local_data');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.tr('profile.title'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textSecondaryFor(context))),
        const SizedBox(height: 8),
        _infoItem(context.tr('profile.name'), name),
        _infoItem('Email', email),
        _infoItem(context.tr('profile.tariff'), plan),
        _infoItem(context.tr('profile.reg_date'), regDate),
        _infoItem(context.tr('profile.sync'), syncLabel),
      ],
    );
  }

  Widget _homeScreenItem(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HomeModulesSettingsScreen())),
          child: Row(
            children: [
              Icon(Icons.dashboard_customize_outlined, color: AppColors.primary, size: 20),
              const SizedBox(width: 12),
              Expanded(child: Text(context.tr('settings.home_screen'), style: TextStyle(fontSize: 16, color: AppColors.textFor(context)))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _supportItem(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportScreen())),
          child: Row(
            children: [
              Icon(Icons.support_agent, color: AppColors.primary, size: 20),
              const SizedBox(width: 12),
              Expanded(child: Text(context.tr('settings.support'), style: TextStyle(fontSize: 16, color: AppColors.textFor(context)))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _exportItem(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: InkWell(
          onTap: () async {
            final now = DateTime.now();
            final picked = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
              initialDateRange: DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
            );
            if (picked != null && context.mounted) {
              final store = context.read<FinanceStore>();
              try {
                await CsvExportService.export(store, picked.start, picked.end);
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export error: $e'), backgroundColor: AppColors.danger));
                }
              }
            }
          },
          child: Row(
            children: [
              Icon(Icons.file_download_outlined, color: AppColors.primary, size: 20),
              const SizedBox(width: 12),
              Expanded(child: Text(context.tr('settings.export_csv'), style: TextStyle(fontSize: 16, color: AppColors.textFor(context)))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _deleteAccountItem(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: InkWell(
          onTap: () => _showDeleteAccountDialog(context),
          child: Row(
            children: [
              Icon(Icons.delete_forever_outlined, color: AppColors.danger, size: 20),
              const SizedBox(width: 12),
              Expanded(child: Text(context.tr('settings.delete_account'), style: TextStyle(fontSize: 16, color: AppColors.danger))),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDeleteAccountDialog(BuildContext context) async {
    final pwdCtrl = TextEditingController();
    var busy = false;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          Future<void> submit() async {
            final password = pwdCtrl.text.trim();
            if (password.isEmpty) return;
            setDialogState(() => busy = true);
            final store = context.read<FinanceStore>();
            try {
              await store.authService.apiService.deleteAccount(password);
              if (!dialogCtx.mounted) return;
              Navigator.pop(dialogCtx);
              await store.handleAccountDeleted();
            } on ApiException catch (e) {
              if (!dialogCtx.mounted) return;
              setDialogState(() => busy = false);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(e.message), backgroundColor: AppColors.danger),
              );
            } catch (e) {
              if (!dialogCtx.mounted) return;
              setDialogState(() => busy = false);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('$e'), backgroundColor: AppColors.danger),
              );
            }
          }

          return AlertDialog(
            title: Text(context.tr('settings.delete_account_title')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('settings.delete_account_warning')),
                const SizedBox(height: 12),
                TextField(
                  controller: pwdCtrl,
                  obscureText: true,
                  autofocus: true,
                  enabled: !busy,
                  keyboardType: TextInputType.visiblePassword,
                  decoration: InputDecoration(
                    hintText: context.tr('settings.delete_account_password_hint'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  onSubmitted: (_) { if (!busy) submit(); },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(dialogCtx),
                child: Text(context.tr('settings.delete_account_cancel')),
              ),
              FilledButton(
                onPressed: busy ? null : submit,
                style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                child: busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(context.tr('settings.delete_account_confirm')),
              ),
            ],
          );
        },
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      pwdCtrl.dispose();
    });
  }
}
