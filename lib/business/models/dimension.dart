/// Единая модель бизнес-разреза (контрагент / проект) для бизнес-режима.
///
/// Серверный источник — `group_tags` + `tags_of_users` (см.
/// `ИНСТРУКЦИЯ_БИЗНЕС_РЕЖИМ.md`, §6–§7). Здесь только то, что нужно UI:
/// идентификатор, тип, группа, имя и «сырые» поля разреза.
library;

/// Тип разреза. Сервер: `group_tags.type`.
enum DimensionType {
  /// `contractor` — контрагент (покупатель/поставщик/сотрудник).
  contractor,

  /// На сервере тип называется **`projects`** во множественном числе,
  /// хотя в UI это «Проект». Соответствие хранится в [apiValue].
  project;

  /// Серверное значение `group_tags.type`.
  String get apiValue => this == DimensionType.contractor ? 'contractor' : 'projects';

  /// UI-ключ перевода (`business.dimension.contractor` / `.project`).
  String get labelKey => 'business.dimension.${apiValue == 'projects' ? 'project' : 'contractor'}';

  /// Разбор значения с сервера. Неизвестное значение не роняет приложение:
  /// возвращает `null`, вызывающий код обязан это обработать.
  static DimensionType? tryParse(String? value) {
    switch (value) {
      case 'contractor':
        return DimensionType.contractor;
      case 'projects':
      case 'project':
        return DimensionType.project;
      default:
        return null;
    }
  }
}

/// Группа (подтип) разреза. Сервер: `group_tags.group`.
enum DimensionGroup {
  buyers,
  suppliers,
  employees,
  projects,
  branch,
  subdivision;

  /// Имя совпадает с серверным значением — используем [name] напрямую.
  String get apiValue => name;

  /// Ключ перевода: `business.group.buyers` и т.д.
  String get labelKey => 'business.group.$name';

  /// Разбор значения с сервера. Учитывает «старые» имена приложения:
  /// `department` → `subdivision`, `project` → `projects`.
  static DimensionGroup? tryParse(String? value) {
    switch (value) {
      case 'department':
        return DimensionGroup.subdivision;
      case 'project':
        return DimensionGroup.projects;
    }
    for (final group in DimensionGroup.values) {
      if (group.name == value) return group;
    }
    return null;
  }
}

/// Группы, допустимые для конкретного типа — валидация на клиенте до запроса.
const Map<DimensionType, Set<DimensionGroup>> kDimensionGroupsByType = {
  DimensionType.contractor: {DimensionGroup.buyers, DimensionGroup.suppliers, DimensionGroup.employees},
  DimensionType.project: {DimensionGroup.projects, DimensionGroup.branch, DimensionGroup.subdivision},
};

class Dimension {
  final int id;
  /// `group_tags.tag_id` — именно его сервер ждёт в `drill_tag_ids`.
  final int tagId;
  final DimensionType type;
  final DimensionGroup group;
  final String name;

  /// Дополнительные поля из `group_tags.fields` (адрес, телефон, оклад…).
  final Map<String, dynamic> fields;

  /// Сколько операций привязано к разрезу. Заполняет только
  /// `dimensions.recent`; у `dimensions.get` — `null`.
  final int? usageCount;

  const Dimension({
    required this.id,
    this.tagId = 0,
    required this.type,
    required this.group,
    required this.name,
    this.fields = const <String, dynamic>{},
    this.usageCount,
  });

  factory Dimension.fromJson(Map<String, dynamic> json) {
    final type = DimensionType.tryParse(json['dimension_type'] as String?);
    final group = DimensionGroup.tryParse(json['dimension_group'] as String?);

    // Битый или чужой ответ не должен ронять список — пропускаем запись.
    if (type == null || group == null) {
      throw const FormatException('unknown dimension type/group');
    }

    final rawFields = json['fields'];
    return Dimension(
      id: (json['id'] as num?)?.toInt() ?? 0,
      tagId: (json['tag_id'] as num?)?.toInt() ?? (json['id'] as num?)?.toInt() ?? 0,
      type: type,
      group: group,
      name: (json['name'] as String?) ?? '',
      fields: rawFields is Map ? rawFields.cast<String, dynamic>() : const <String, dynamic>{},
      usageCount: (json['usage_count'] as num?)?.toInt(),
    );
  }
}

/// Черновик создания/редактирования разреза.
class DimensionDraft {
  final DimensionType type;
  final DimensionGroup group;
  final String name;
  final Map<String, dynamic> fields;

  const DimensionDraft({
    required this.type,
    required this.group,
    required this.name,
    this.fields = const <String, dynamic>{},
  });

  /// `fields` кладём «плоско» рядом с `name` — сервер сам отделит их
  /// в `group_tags.fields` (см. `DimensionsData::prepareFields`).
  Map<String, dynamic> toJson() => <String, dynamic>{
        'dimension_type': type.apiValue,
        'dimension_group': group.apiValue,
        'name': name,
        ...fields,
      };

  @override
  String toString() => 'DimensionDraft(${type.apiValue}/${group.apiValue}: $name)';
}

/// Поле формы разреза из `dimensions.schema`.
class DimensionSchemaField {
  final String name;
  final String label;
  final String type;

  /// Обязательность. Сервер пока помечает обязательным только `name`.
  final bool required;

  const DimensionSchemaField({
    required this.name,
    required this.label,
    required this.type,
    this.required = false,
  });

  factory DimensionSchemaField.fromJson(Map<String, dynamic> json) => DimensionSchemaField(
        name: (json['name'] as String?) ?? '',
        label: (json['label'] as String?) ?? '',
        type: (json['type'] as String?) ?? 'text',
        required: json['required'] == true,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'label': label,
        'type': type,
        'required': required,
      };
}

/// Поля, которые UI читает из [Dimension.fields], если они есть.
///
/// В демо-режиме репозиторий кладёт сюда `expense`/`depth` из мокапа;
/// на реальном сервере этих полей нет → значения равны нулю, и экран
/// должен переключаться на [Dimension.usageCount] (см. §8.5 инструкции).
extension DimensionUiFields on Dimension {
  /// Сумма операций по разрезу (только мокап; этап 2 — отчёты).
  double get expense => (fields['expense'] as num?)?.toDouble() ?? 0;

  /// Вложенность в дереве проектов (только мокап; этап 3 — `treeget`).
  int get depth => (fields['depth'] as num?)?.toInt() ?? 0;

  /// Телефон контрагента (есть и в мокапе, и на сервере).
  String get phone => (fields['phone'] as String?) ?? '';

  /// Количество операций, привязанных к разрезу (заполняет `dimensions.recent`).
  int get usage => usageCount ?? 0;
}
