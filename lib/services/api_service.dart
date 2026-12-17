import 'package:flutter/foundation.dart';
import '../models/account.dart';
import '../models/operation.dart';
import '../models/category.dart' as cat;
import '../models/user.dart';
import '../utils/currency_utils.dart';
import '../models/tag.dart';
import '../models/operation_template.dart';
import 'api_client.dart';

class ApiService {
  final ApiClient _client;
  ApiService(this._client);

  String _transactKey() => DateTime.now().microsecondsSinceEpoch.toString();

  Map<String, String> _writeParams([Map<String, String>? extra, String? transactKey]) {
    final params = <String, String>{'transact_key': transactKey ?? _transactKey()};
    if (extra != null) params.addAll(extra);
    return params;
  }

  ApiClient get client => _client;

  Future<List<Account>> getAccounts() async {
    final json = await _client.get('accounts.get', params: {
      'fields': 'id,name,type_id,currency_id,state,balance,init_balance,description,created_at,updated_at,user_id',
    });
    return _parseList(json, 'accounts', Account.fromJson);
  }

  Future<List<Operation>> getOperations({String? from, String? to}) async {
    // ВАЖНО: серверный operations.get игнорирует/ломает фильтр `from`
    // (возвращает 0 операций при любом формате даты). Поэтому НЕ шлём
    // from/to — грузим всю историю, иначе приложение показывает пустой список.
    // Intentionally not sending from/to to operations.get (server may return 0).
    // "Whole history" (no from/to) is a heavy query: the server walks every
    // operation of the user and often needs more than the default 10s.
    // from/to are intentionally not sent: every call loads the whole history.
    // Use the long timeout for all of them.
    final json = await _client.get(
      'operations.get',
      params: null,
      timeout: const Duration(seconds: 90),
    );
    final result = <Operation>[];
    final seenIds = <String>{};
    final seenClients = <String>{};

    void extractOps(dynamic node) {
      if (node is List) {
        for (final item in node) {
          if (item is Map && item.containsKey('id') && item.containsKey('date')) {
            final op = Operation.fromJson(item.cast<String, dynamic>());
            if (op.id.isNotEmpty && seenIds.contains(op.id)) continue;
            final client = op.clientId;
            if (client != null && client.isNotEmpty) {
              if (seenClients.contains(client)) continue;
              seenClients.add(client);
            }
            if (op.id.isNotEmpty) seenIds.add(op.id);
            result.add(op);
          }
        }
      } else if (node is Map) {
        for (final v in node.values) {
          extractOps(v);
        }
      }
    }

    try {
      extractOps(json);
    } catch (e) {
      debugPrint('extractOps error: $e');
    }
    return result;
  }

  Future<List<cat.Category>> getCategories() async {
    final json = await _client.get('categories.get');
    return _parseList(json, 'categories', cat.Category.fromJson);
  }

  Future<BudgetInfo> getBudget() async {
    final json = await _client.get('budget.get');
    return _parseBudget(json);
  }

  Future<User> getUser() async {
    final json = await _client.get('users.get');
    final list = json['users'] as List<dynamic>?;
    if (list == null || list.isEmpty) throw ApiException('User not found', 'NOT_FOUND');
    final user = User.fromJson(list.first as Map<String, dynamic>);
    // При удалении аккаунта на сайте сервер зачищает login/name/mail,
    // но OAuth-токен при этом остаётся валидным. Пустые все три поля для
    // аутентифицированного пользователя = аккаунт удалён.
    if (user.login.isEmpty && user.name.isEmpty && user.email.isEmpty) {
      throw ApiException('Account deleted', 'ACCOUNT_DELETED');
    }
    return user;
  }

  /// Удаляет аккаунт на сервере (users.delete). Требует пароль пользователя.
  /// При неверном/пустом пароле сервер отвечает ошибкой INVALID_PASSWORD /
  /// MISSING_PASSWORD — здесь она уходит как ApiException.
  Future<void> deleteAccount(String password) async {
    await _client.post('users.delete', params: _writeParams(), body: {
      'request': {'request_data': {'password': password}},
    });
  }

  /// Saves account-wide user currency list via master.set.
  Future<void> setUserCurrencies(List<String> codes, {String? defaultCode, List<Map<String, dynamic>>? currencies}) async {
    String idFor(String code) {
      final fromApi = currencies?.where((c) {
            final id = c['id']?.toString() ?? '';
            final apiCode = currencyIdToCode[id] ?? c['symbol']?.toString() ?? '';
            return apiCode == code;
          }).firstOrNull?['id']?.toString();
      return fromApi ?? currencyCodeToId[code] ?? code;
    }
    final ids = codes.map(idFor).toList();
    final payload = <String, dynamic>{
      'currency_list': ids,
      'replace_currency_list': true,
    };
    if (defaultCode != null) payload['currency_default'] = idFor(defaultCode);
    await _client.post(
      'master.set',
      body: {'request': {'request_data': payload}},
    );
  }

  Future<List<Tag>> getTags() async {
    final json = await _client.get('tags.get');
    return _parseList(json, 'tags', Tag.fromJson);
  }

  /// Fetches planned (calendar) payments via API v2 `calendar.get`.
  Future<List<Map<String, dynamic>>> getPlannedPayments() async {
    return _client.getCalendarEventsV2();
  }

  Future<dynamic> addTag(Map<String, dynamic> body) async {
    final json = await _client.post('tags.post', params: _writeParams(), body: {'request': {'request_data': body}});
    return json;
  }

  Future<void> setTag(Map<String, dynamic> body, {required String tagId}) async {
    await _client.post('tags.set', params: _writeParams({'tag_id': tagId}), body: {'request': {'request_data': body}});
  }

  Future<List<OperationTemplate>> getTemplates() async {
    final json = await _client.get('operationPatterns.get');
    return _parseList(json, 'operationPatterns', OperationTemplate.fromJson);
  }

  Future<Map<String, dynamic>> addTemplate(Map<String, dynamic> body, {String? options}) async {
    final params = <String, String>{};
    if (options != null) params['options'] = options;
    final json = await _client.post('operationPatterns.post', params: _writeParams(params), body: {'request': {'request_data': body}});
    return json;
  }

  Future<void> setTemplate(Map<String, dynamic> body, {required String operationPatternId}) async {
    await _client.post('operationPatterns.set', params: _writeParams({'operation_pattern_id': operationPatternId}), body: {'request': {'request_data': body}});
  }

  Future<List<Map<String, dynamic>>> getCurrencies() async {
    final json = await _client.get('currencies.get');
    final list = json['currencies'] as List<dynamic>?;
    if (list == null) return [];
    return list.cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> getSystemCategories() async {
    final json = await _client.get('systemCategories.get');
    final list = json['systemCategories'] as List<dynamic>?;
    if (list == null) return [];
    return list.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> addCategory(Map<String, dynamic> body, {String? options}) async {
    final params = <String, String>{};
    if (options != null) params['options'] = options;
    final json = await _client.post('categories.post', params: _writeParams(params), body: {'request': {'request_data': body}});
    return json;
  }

  Future<void> setCategory(Map<String, dynamic> body, {required String categoryId, String? options}) async {
    final params = <String, String>{'category_id': categoryId};
    if (options != null) params['options'] = options;
    await _client.post('categories.set', params: _writeParams(params), body: {'request': {'request_data': body}});
  }

  Future<Map<String, dynamic>> addAccount(Map<String, dynamic> body, {String? options}) async {
    final params = <String, String>{};
    if (options != null) params['options'] = options;
    final json = await _client.post('accounts.post', params: _writeParams({...params, 'options': 'client'}), body: {'request': {'request_data': body}});
    return json;
  }

  Future<void> setAccount(Map<String, dynamic> body, {required String accountId}) async {
    await _client.post('accounts.set', params: _writeParams({'account_id': accountId}), body: {'request': {'request_data': body}});
  }

  Future<Map<String, dynamic>> addOperation(Map<String, dynamic> body, {String? transactKey}) async {
    final json = await _client.post(
      'operations.post',
      params: _writeParams({'options': 'client'}, transactKey),
      body: {'request': {'request_data': body}},
    );
    return json;
  }

  Future<void> setOperation(Map<String, dynamic> body, {String? operationId, String? transactKey}) async {
    await _client.post(
      'operations.set',
      params: _writeParams(operationId != null ? {'operation_id': operationId} : null, transactKey),
      body: {'request': {'request_data': body}},
    );
  }

  Future<List<Map<String, dynamic>>> getGoals() async {
    final json = await _client.get('users.get', params: {'fields': 'goals'});
    final list = json['goals'] as List<dynamic>?;
    if (list == null) return [];
    return list.cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> getTargets() async {
    final json = await _client.get('targets.get');
    final list = json['targets'] as List<dynamic>?;
    if (list == null) return [];
    return list.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> addTarget(Map<String, dynamic> body) async {
    final json = await _client.post('targets.post', params: _writeParams({'options': 'client'}), body: {'request': {'request_data': {'targets': [body]}}});
    return json;
  }

  Future<void> setTarget(Map<String, dynamic> body, {required String targetId}) async {
    await _client.post('targets.set', params: _writeParams({'target_id': targetId}), body: {'request': {'request_data': {'targets': [{'id': targetId, ...body}]}}});
  }

  /// v2 returns `response_data.budgets[]` with `id`, `category_id`, `planned`,
  /// `spent`, `period`, `date_start`. The site keeps one row per category per
  /// period, so callers must not assume `category_id` is unique.
  Future<List<Map<String, dynamic>>> getBudgetCategories() async {
    final json = await _client.get('budget.categoriesget', params: {
      'fields': 'id,category_id,planned,spent,period,date_start',
    });
    return _parseList(json, 'budgets', (m) => m);
  }

  /// `budget.categoriespost` accepts a single object, not a `budgets` array.
  Future<Map<String, dynamic>> addBudgetCategory({
    required String categoryId,
    required String planned,
  }) async {
    final json = await _client.post('budget.categoriespost', params: _writeParams({'options': 'client'}), body: {
      'request': {
        'request_data': {'category_id': categoryId, 'planned': planned},
      },
    });
    return json;
  }

  /// `budget.categoriesset` requires `id`, `category_id` and `planned` in the
  /// same object. Setting `planned` to `0.00` clears the plan for that period.
  Future<void> setBudgetCategory({
    required String id,
    required String categoryId,
    required String planned,
  }) async {
    await _client.post('budget.categoriesset', params: _writeParams(), body: {
      'request': {
        'request_data': {'id': id, 'category_id': categoryId, 'planned': planned},
      },
    });
  }

  Future<List<Map<String, dynamic>>> getGoalTemplates() async {
    final json = await _client.get('operationPatterns.get');
    final list = json['operationPatterns'] as List<dynamic>?;
    if (list == null) return [];
    return list
        .cast<Map<String, dynamic>>()
        .where((m) {
          final t = m['type'];
          return (t is String && t == '4') || (t is int && t == 4);
        })
        .toList();
  }

  Future<Map<String, dynamic>> addGoalTemplate(Map<String, dynamic> body) async {
    final json = await _client.post('operationPatterns.post', params: _writeParams({'options': 'client'}), body: {'request': {'request_data': body}});
    return json;
  }

  Future<void> setGoalTemplate(Map<String, dynamic> body, {required String id}) async {
    await _client.post('operationPatterns.set', params: _writeParams({'operation_pattern_id': id}), body: {'request': {'request_data': body}});
  }

  List<T> _parseList<T>(Map<String, dynamic> data, String key, T Function(Map<String, dynamic>) fromJson) {
    final list = data[key] as List<dynamic>?;
    if (list == null) return [];
    return list.cast<Map<String, dynamic>>().map(fromJson).toList();
  }

  BudgetInfo _parseBudget(Map<String, dynamic> data) {
    final budget = data['budget'] as Map<String, dynamic>?;
    final planned = double.tryParse(budget?['planned']?.toString() ?? '0') ?? 0;
    final spent = double.tryParse(budget?['spent']?.toString() ?? '0') ?? 0;
    final dateStart = budget?['date_start']?.toString() ?? '';
    final dateEnd = budget?['date_end']?.toString() ?? '';
    return BudgetInfo(planned: planned, spent: spent, dateStart: dateStart, dateEnd: dateEnd);
  }
}

class BudgetInfo {
  final double planned;
  final double spent;
  final String dateStart;
  final String dateEnd;
  BudgetInfo({required this.planned, required this.spent, this.dateStart = '', this.dateEnd = ''});
}
