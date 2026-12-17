import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/dimensions_repository_provider.dart';

/// Состояние бизнес-режима.
///
/// По ТЗ v3 (п. 5.1.2) переключателя в проде быть не должно: режим определяется
/// по логину через `account_type` из `users.get`. Тумблер в «Ещё» работает
/// только в демо-сборке (`BUSINESS_MOCK=true`), чтобы показать оба режима на
/// одном устройстве.
class BusinessMode extends ChangeNotifier {
  static const _prefsKey = 'easyfinance_business_mock';

  bool _mockEnabled = true;
  String _accountType = 'individual';
  /// id дочернего пользователя (0 = владелец). Приходит из users.get.
  int _multiId = 0;
  bool _serverEnabled = true;

  /// Мокап-тумблер из экрана «Ещё». Работает только в демо-сборке.
  bool get mockEnabled => _mockEnabled;

  /// Режим организации. В проде — единственный источник истины (ТЗ 5.1.2).
  bool get isCompany => _accountType == 'company';

  /// Что видит приложение. В мокап-сборке побеждает тумблер.
  bool get serverEnabled => _serverEnabled;

  bool get enabled =>
      kBusinessMockEnabled ? _mockEnabled : (isCompany && _serverEnabled);

  /// Дочерний логин: доступ к настройкам/тарифам/управлению доступом закрыт.
  bool get isMultiUser => _multiId > 0;
  int get multiId => _multiId;

  void setAccountType(String value,
      {int multiId = 0, bool serverEnabled = true}) {
    final normalized = value.trim().toLowerCase();
    if (_accountType == normalized &&
        _multiId == multiId &&
        _serverEnabled == serverEnabled) {
      return;
    }
    _accountType = normalized;
    _multiId = multiId;
    _serverEnabled = serverEnabled;
    notifyListeners();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _mockEnabled = prefs.getBool(_prefsKey) ?? true;
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    if (_mockEnabled == value) return;
    _mockEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsKey, value);
  }

  Future<void> toggle() => setEnabled(!_mockEnabled);
}
