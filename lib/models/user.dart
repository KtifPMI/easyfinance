import 'dart:convert';

import '../utils/currency_utils.dart';

class User {
  final String id;
  final String name;
  final String email;
  final String login;
  final String accountType;
  /// id дочернего пользователя из users_multi; 0 = вход владельца.
  final int multiId;
  /// Серверный feature-flag бизнес-режима (users.get → business_enabled).
  final bool businessEnabled;
  final int? tariffId;
  final bool tariffPaid;
  final DateTime? tariffEnd;
  final String currency;
  /// ISO-коды валют, разрешённых пользователю (users.get -> currency_list).
  final List<String> currencyCodes;
  final DateTime? registeredAt;

  User({
    required this.id,
    required this.name,
    required this.email,
    this.login = '',
    this.accountType = 'individual',
    this.multiId = 0,
    this.businessEnabled = true,
    this.tariffId,
    this.tariffPaid = false,
    this.tariffEnd,
    this.currency = 'RUB',
    this.currencyCodes = const<String>[],
    this.registeredAt,
  });

  bool get isPremium => tariffEnd != null && tariffEnd!.isAfter(DateTime.now());

  /// Дочерний логин: данные restrictions накладывает сервер и UI.
  bool get isMultiUser => multiId > 0;

  /// Ключ локализованного названия тарифа.
  /// Значения tariff_id совпадают с Тарифы на сайте:
  /// 1 — Начальный, 2 — Базовый, 3 — Продвинутый, 4 — Бизнес.
  /// Если сервер не прислал tariff_id, сохраняем старое поведение (Premium/Free).
  String get tariffNameKey {
    switch (tariffId) {
      case 1:
        return 'profile.tariff.tier1';
      case 2:
        return 'profile.tariff.tier2';
      case 3:
        return 'profile.tariff.tier3';
      case 4:
        return 'profile.tariff.tier4';
      default:
        return isPremium ? 'profile.premium' : 'profile.free';
    }
  }

  factory User.fromJson(Map<String, dynamic> json) {
    final tariffStr = json['tariff_duration']?.toString();
    DateTime? tariffEnd;
    if (tariffStr != null && tariffStr.isNotEmpty) {
      tariffEnd = DateTime.tryParse(tariffStr.replaceAll('  ', 'T'));
    }
    DateTime? registeredAt;
    final regStr = json['created_at']?.toString();
    if (regStr != null && regStr.isNotEmpty) {
      registeredAt = DateTime.tryParse(regStr.replaceAll('  ', 'T'));
    }
    return User(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? json['title']?.toString() ?? '',
      email: json['mail']?.toString() ?? json['email']?.toString() ?? '',
      login: json['login']?.toString() ?? '',
      accountType: json['account_type']?.toString() ?? 'individual',
      multiId: int.tryParse(json['multi_id']?.toString() ?? '0') ?? 0,
      businessEnabled: _parseBool(json['business_enabled']),
      tariffId: int.tryParse(json['tariff_id']?.toString() ?? ''),
      tariffPaid: json['tariff_paid'] == true || json['tariff_paid']?.toString() == 'true',
      tariffEnd: tariffEnd,
      currency: _currencyFromJson(json),
      currencyCodes: _parseCurrencyCodes(json['currency_list']),
      registeredAt: registeredAt,
    );
  }

  static List<String> _parseCurrencyCodes(dynamic value) {
    final out = <String>{};
    void addOne(dynamic v) {
      if (v == null) return;
      final s = v.toString().trim().toUpperCase();
      if (s.isEmpty) return;
      if (s.length == 3 && RegExp(r'^[A-Z]{3}$').hasMatch(s)) {
        out.add(s);
        return;
      }
      final idCode = currencyIdToCode[s];
      if (idCode != null) out.add(idCode);
    }

    if (value is List) {
      for (final v in value) { addOne(v); }
      return out.toList();
    }
    if (value is! String) return out.toList();

    var s = value.trim();

    // PHP serialized array, e.g. a:6:{i:0;i:3;i:1;i:16;...} or
    // a:3:{i:0;s:1:"1";i:1;s:1:"2";...}
    if (s.startsWith('a:')) {
      final serialized = RegExp(r'i:\d+;(?:i:(\d+)|s:\d+:"([^"]*)")');
      for (final m in serialized.allMatches(s)) {
        final id = m.group(1);
        final raw = m.group(2);
        if (id != null) {
          addOne(currencyIdToCode[id] ?? id);
        } else if (raw != null) {
          addOne(currencyIdToCode[raw] ?? raw);
        }
      }
      if (out.isNotEmpty) return out.toList();
    }

    if (s.startsWith('[') || s.startsWith('{')) {
      try {
        final decoded = jsonDecode(s);
        if (decoded is List) {
          for (final v in decoded) { addOne(v); }
        } else if (decoded is Map && decoded['currency_list'] is List) {
          for (final v in decoded['currency_list'] as List) { addOne(v); }
        }
      } catch (_) {}
      if (out.isNotEmpty) return out.toList();
    }

    for (final part in s.split(RegExp(r'[,\s;:{}"]+'))) { addOne(part); }
    return out.toList();
  }

  static bool _parseBool(dynamic value, {bool fallback = true}) {
    if (value == null) return fallback;
    if (value is bool) return value;
    final v = value.toString().toLowerCase();
    if (v == 'true' || v == '1') return true;
    if (v == 'false' || v == '0') return false;
    return fallback;
  }

  /// Код валюты: из кеша (`currency`, как пишет [toJson]) или из ответа сервера (id в `currency_default`).
  static String _currencyFromJson(Map<String, dynamic> json) {
    final code = json['currency']?.toString();
    if (code != null && code.length == 3) return code.toUpperCase();
    return currencyIdToCode[json['currency_default']?.toString() ?? json['default_currency']?.toString()] ?? 'RUB';
  }

  User copyWith({
    String? id,
    String? name,
    String? email,
    String? login,
    String? accountType,
    int? multiId,
    bool? businessEnabled,
    int? tariffId,
    bool? tariffPaid,
    DateTime? tariffEnd,
    String? currency,
    List<String>? currencyCodes,
    DateTime? registeredAt,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      login: login ?? this.login,
      accountType: accountType ?? this.accountType,
      multiId: multiId ?? this.multiId,
      businessEnabled: businessEnabled ?? this.businessEnabled,
      tariffId: tariffId ?? this.tariffId,
      tariffPaid: tariffPaid ?? this.tariffPaid,
      tariffEnd: tariffEnd ?? this.tariffEnd,
      currency: currency ?? this.currency,
      currencyCodes: currencyCodes ?? this.currencyCodes,
      registeredAt: registeredAt ?? this.registeredAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id, 'name': name, 'email': email, 'login': login,
    'account_type': accountType, 'multi_id': multiId,
    'business_enabled': businessEnabled, 'currency': currency,
    'currency_list': currencyCodes,
    'tariff_id': tariffId, 'tariff_paid': tariffPaid,
    'tariff_end': tariffEnd?.toIso8601String(),
    'created_at': registeredAt?.toIso8601String(),
  };
}
