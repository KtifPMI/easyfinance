import '../models/dimension.dart';

/// Единая точка доступа к бизнес-разрезам.
///
/// Экраны зависят только от этого интерфейса, поэтому смена источника
/// данных (мок → API) не требует правок UI. Реализации:
///  * [DimensionsApiRepository] — реальный v2 (`dimensions.*`);
///  * `DimensionsMockRepository` — демо-данные для `BUSINESS_MOCK`.
abstract class DimensionsRepository {
  /// Список разрезов. `group == null` — все группы типа [type].
  ///
  /// [includeArchived] добавляет архивные записи (`options=archived`).
  Future<List<Dimension>> get({
    required DimensionType type,
    DimensionGroup? group,
    int? id,
    bool includeArchived = false,
  });

  /// Схема полей для формы создания/редактирования.
  Future<List<DimensionSchemaField>> schema({
    required DimensionType type,
    required DimensionGroup group,
  });

  /// Создаёт разрез, возвращает его `id`.
  Future<int> create(DimensionDraft draft);

  /// Полное обновление разреза: отсутствующие в [draft] поля будут затёрты
  /// (сервер работает в режиме полной замены `fields`).
  Future<void> update(int id, DimensionDraft draft);

  Future<void> delete(int id);

  /// Недавно используемые разрезы, отсортированы по частоте использования.
  Future<List<Dimension>> recent({
    required DimensionType type,
    DimensionGroup? group,
    int limit = 10,
  });

  /// Привязывает разрезы к операции (ТЗ 5.4.1: один контрагент + один проект).
  /// Переданный `null` снимает разрез соответствующего типа.
  Future<void> setForOperation({
    required int operationId,
    int? contractorId,
    int? projectId,
  });

  /// Снимает оба разреза с операции.
  Future<void> clearForOperation(int operationId);
}

/// Ошибка доступа к разрезам с кодом сервера для локализации.
class DimensionsException implements Exception {
  /// Код из `app.yml`/`errors` (например `dimension_name_exists`).
  final String code;
  final String message;

  const DimensionsException(this.code, this.message);

  @override
  String toString() => 'DimensionsException($code): $message';
}

/// Код ошибки сервера → ключ перевода.
///
/// Вызывать на уровне репозитория, не на экране: экрану достаточно
/// показать [DimensionsException.message] или перевод по ключу.
String dimensionErrorKey(String code) {
  switch (code) {
    case 'dimension_name_exists':
      return 'business.error.name_exists';
    case 'dimension_not_found':
    case 'dimension_required_id':
      return 'business.error.not_found';
    case 'offline':
    case 'network':
      return 'business.error.offline';
    default:
      return 'business.error.generic';
  }
}

/// Код ошибки → человекочитаемый текст, если сервер ничего не прислал.
String dimensionErrorText(String code) {
  switch (code) {
    case 'dimension_name_exists':
      return 'Название уже занято';
    case 'dimension_not_found':
    case 'dimension_required_id':
      return 'Запись не найдена';
    case 'dimension_name_comma':
      return 'Запрещены запятые в названии';
    default:
      return 'Не удалось загрузить данные';
  }
}
