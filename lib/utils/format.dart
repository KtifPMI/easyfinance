import 'package:flutter/widgets.dart';
import 'package:easy_localization/easy_localization.dart';
import '../models/operation.dart';
import '../utils/currency_utils.dart';

bool showKopeks = true;
bool showKopeksInOps = true;
bool showKopeksInReports = true;

bool _boundShowKopeks = true;
bool _boundShowKopeksInOps = true;
bool _boundShowKopeksInReports = true;
bool _formatBound = false;

bool shouldShowKopeksInReports() => _formatBound ? _boundShowKopeksInReports : showKopeksInReports;

void bindFormatSettings(bool kopeks, bool kopeksInOps, [bool? kopeksInReports]) {
  _boundShowKopeks = kopeks;
  _boundShowKopeksInOps = kopeksInOps;
  _boundShowKopeksInReports = kopeksInReports ?? showKopeksInReports;
  _formatBound = true;
}

String _formatMoneyWithKopeksCore(double amount, {String currency = 'RUB'}) {
  final symbol = currencySymbol(currency);
  final sign = amount < 0 ? '-' : '';
  final abs = amount.abs();
  final parts = abs.toStringAsFixed(2).split('.');
  final intPart = parts[0].replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]} ',
  );
  final locale = Intl.defaultLocale ?? 'ru';
  final after = signAfterAmount(locale: locale, currency: currency);
  final number = '$sign$intPart.${parts[1]}';
  return after ? '$number $symbol' : '$symbol$number';
}

String _formatMoneyWholeCore(double amount, {String currency = 'RUB'}) {
  final symbol = currencySymbol(currency);
  final sign = amount < 0 ? '-' : '';
  final abs = amount.abs();
  final intPart = abs.floor().toString().replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]} ',
  );
  final locale = Intl.defaultLocale ?? 'ru';
  final after = signAfterAmount(locale: locale, currency: currency);
  final number = '$sign$intPart';
  return after ? '$number $symbol' : '$symbol$number';
}

String formatApiDateTime([DateTime? dt]) {
  final now = dt ?? DateTime.now();
  final tz = now.timeZoneOffset;
  final tzStr = '${tz.isNegative ? '-' : '+'}${tz.inHours.abs().toString().padLeft(2, '0')}:${(tz.inMinutes % 60).abs().toString().padLeft(2, '0')}';
  return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}T${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}$tzStr';
}

String formatMoneyOps(double amount, {String currency = 'RUB'}) {
  final hide = _formatBound ? !_boundShowKopeksInOps : !showKopeksInOps;
  if (hide) {
    return formatMoneyWhole(amount, currency: currency);
  }
  return _formatMoneyWithKopeks(amount, currency: currency);
}

String formatMoney(double amount, {String currency = 'RUB'}) {
  final hide = _formatBound ? !_boundShowKopeks : !showKopeks;
  if (hide) {
    return formatMoneyWhole(amount, currency: currency);
  }
  return _formatMoneyWithKopeks(amount, currency: currency);
}

String formatMoneyReports(double amount, {String currency = 'RUB'}) {
  if (!shouldShowKopeksInReports()) {
    return formatMoneyWhole(amount, currency: currency);
  }
  return _formatMoneyWithKopeks(amount, currency: currency);
}

String _formatMoneyWithKopeks(double amount, {String currency = 'RUB'}) => _formatMoneyWithKopeksCore(amount, currency: currency);

String formatMoneyWhole(double amount, {String currency = 'RUB'}) => _formatMoneyWholeCore(amount, currency: currency);

String formatSignedMoney(double amount, {String currency = 'RUB'}) {
  final sign = amount > 0 ? '+' : '';
  return '$sign${formatMoney(amount, currency: currency)}';
}

String formatDate(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  final locale = Intl.defaultLocale ?? 'ru';
  final month = DateFormat.MMM(locale).format(d);
  return '${d.day.toString().padLeft(2, '0')} $month';
}

String formatDateLong(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  final locale = Intl.defaultLocale ?? 'ru';
  return DateFormat.yMMMd(locale).format(d);
}

String formatDayLabel(String iso, BuildContext context) {
  final date = DateTime.tryParse(iso);
  if (date == null) return iso;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = today.add(const Duration(days: 1));
  final yesterday = today.subtract(const Duration(days: 1));
  final d = DateTime(date.year, date.month, date.day);

  if (d == today) return context.tr('date.today');
  if (d == yesterday) return context.tr('date.yesterday');
  if (d == tomorrow) return context.tr('date.tomorrow');
  return formatDateLong(iso);
}

List<MapEntry<String, List<Operation>>> groupByDay(List<Operation> items) {
  final map = <String, List<Operation>>{};
  for (final item in items) {
    final key = item.date.length >= 10 ? item.date.substring(0, 10) : item.date;
    map.putIfAbsent(key, () => []);
    map[key]!.add(item);
  }
  final entries = map.entries.toList();
  entries.sort((a, b) => b.key.compareTo(a.key));
  return entries;
}
