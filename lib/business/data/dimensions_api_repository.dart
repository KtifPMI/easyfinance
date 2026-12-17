import '../../services/api_client.dart';
import '../models/dimension.dart';
import 'dimensions_repository.dart';

/// Реализация поверх существующего `ApiClient` (v2, `api.easyfinance.ru/v2/`).
///
/// Не создавать второй HTTP-клиент и не дублировать подпись `sig` —
/// она уже внутри `ApiClient`.
///
/// Контракт методов: `ИНСТРУКЦИЯ_БИЗНЕС_РЕЖИМ.md`, §7.
class DimensionsApiRepository implements DimensionsRepository {
  final ApiClient _api;

  DimensionsApiRepository(this._api);

  @override
  Future<List<Dimension>> get({
    required DimensionType type,
    DimensionGroup? group,
    int? id,
    bool includeArchived = false,
  }) async {
    final params = <String, String>{
      'dimension_type': type.apiValue,
      if (group != null) 'dimension_group': group.apiValue,
      if (id != null) 'dimension_id': '$id',
      if (includeArchived) 'options': 'archived',
    };
    final json = await _call(() => _api.get('dimensions.get', params: params));
    return _parseList(json);
  }

  @override
  Future<List<DimensionSchemaField>> schema({
    required DimensionType type,
    required DimensionGroup group,
  }) async {
    final json = await _call(() => _api.get('dimensions.schema', params: <String, String>{
      'dimension_type': type.apiValue,
      'dimension_group': group.apiValue,
    }));

    final list = _dimensions(json);
    if (list.isEmpty) return const <DimensionSchemaField>[];

    final first = list.first;
    if (first is! Map) return const <DimensionSchemaField>[];
    final fields = first['fields'];
    if (fields is! List) return const <DimensionSchemaField>[];

    return fields
        .whereType<Map>()
        .map((field) => DimensionSchemaField.fromJson(field.cast<String, dynamic>()))
        .toList(growable: false);
  }

  @override
  Future<int> create(DimensionDraft draft) async {
    final json = await _call(() => _api.post(
      'dimensions.post',
      body: <String, dynamic>{
        'request': <String, dynamic>{
          'request_data': <String, dynamic>{
            'dimensions': <dynamic>[draft.toJson()],
          },
        },
      },
    ));

    final list = _dimensions(json);
    if (list.isEmpty) {
      throw const DimensionsException('EMPTY_RESPONSE', 'dimensions.post вернул пустой ответ');
    }
    final first = list.first;
    // Сервер отдаёт id строкой ("36532"), мок — num. Поддерживаем оба вида.
    final rawId = first is Map ? first['id'] : null;
    final id = rawId is num ? rawId.toInt() : int.tryParse(rawId?.toString() ?? '');
    if (id == null) {
      throw const DimensionsException('EMPTY_RESPONSE', 'dimensions.post вернул запись без id');
    }
    return id;
  }

  @override
  Future<void> update(int id, DimensionDraft draft) async {
    await _call(() => _api.post(
      'dimensions.set',
      body: <String, dynamic>{
        'request': <String, dynamic>{
          'request_data': <String, dynamic>{
            'dimensions': <dynamic>[<String, dynamic>{'id': id, ...draft.toJson()}],
          },
        },
      },
    ));
  }

  @override
  Future<void> delete(int id) async {
    // Мутация через POST: тело обязательно, но допускается `request_data: {}`
    // — так же работает `calendar.delete` в этом клиенте.
    await _call(() => _api.post(
      'dimensions.delete',
      params: <String, String>{'dimension_id': '$id'},
      body: <String, dynamic>{'request': <String, dynamic>{'request_data': <String, dynamic>{}}},
    ));
  }

  @override
  Future<List<Dimension>> recent({
    required DimensionType type,
    DimensionGroup? group,
    int limit = 10,
  }) async {
    final params = <String, String>{
      'dimension_type': type.apiValue,
      if (group != null) 'dimension_group': group.apiValue,
      'limit': '$limit',
    };
    final json = await _call(() => _api.get('dimensions.recent', params: params));
    return _parseList(json);
  }

  @override
  Future<void> setForOperation({
    required int operationId,
    int? contractorId,
    int? projectId,
  }) async {
    await _call(() => _api.post(
      'dimensions.operationset',
      body: <String, dynamic>{
        'request': <String, dynamic>{
          'request_data': <String, dynamic>{
            'dimensions': <dynamic>[
              <String, dynamic>{
                'operation_id': operationId,
                // Отсутствие ключа = снять разрез этого типа (серверное правило).
                if (contractorId != null) 'contractor_id': contractorId,
                if (projectId != null) 'project_id': projectId,
              },
            ],
          },
        },
      },
    ));
  }

  @override
  Future<void> clearForOperation(int operationId) async {
    await _call(() => _api.get('dimensions.operationclear', params: <String, String>{
      'operation_id': '$operationId',
    }));
  }

  /// Приводит ошибку HTTP-клиента к ошибке домена.
  Future<T> _call<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on ApiException catch (e) {
      throw DimensionsException(e.code, e.message);
    } on DimensionsException {
      rethrow;
    } catch (e) {
      throw DimensionsException('offline', e.toString());
    }
  }

  static List<dynamic> _dimensions(Map<String, dynamic> json) {
    final raw = json['dimensions'];
    return raw is List ? raw : const <dynamic>[];
  }

  static List<Dimension> _parseList(Map<String, dynamic> json) {
    final result = <Dimension>[];
    for (final item in _dimensions(json)) {
      if (item is! Map) continue;
      try {
        result.add(Dimension.fromJson(item.cast<String, dynamic>()));
      } on FormatException {
        // Неизвестная группа/тип — запись пропускаем, остальные отдаём.
        continue;
      }
    }
    return result;
  }
}
