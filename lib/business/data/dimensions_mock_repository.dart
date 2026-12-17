import '../models/dimension.dart';
import '../mock_data.dart';
import 'dimensions_repository.dart';

/// Демо-реализация на данных мокапа.
///
/// Нужна, чтобы бизнес-режим работал без сервера и чтобы экраны уже
/// зависели от [DimensionsRepository], а не от `mock_data.dart` напрямую.
/// Включается флагом сборки `--dart-define=BUSINESS_MOCK=true`
/// (см. `dimensions_repository_provider.dart`).
class DimensionsMockRepository implements DimensionsRepository {
  /// Локальное состояние, чтобы create/update/delete работали как в API.
  final List<Dimension> _projects = List<Dimension>.of(_fromProjects());
  final List<Dimension> _contractors = List<Dimension>.of(_fromContractors());

  static List<Dimension> _fromProjects() => BusinessMockData.projects
      .map((p) => Dimension(
            id: int.tryParse(p.id) ?? 0,
            type: DimensionType.project,
            group: _projectGroup(p.type),
            name: p.title,
            fields: <String, dynamic>{
              'expense': p.expense,
              'depth': p.depth,
            },
          ))
      .toList(growable: true);

  static List<Dimension> _fromContractors() => BusinessMockData.contractors
      .map((c) => Dimension(
            id: int.tryParse(c.id) ?? 0,
            type: DimensionType.contractor,
            group: _contractorGroup(c.type),
            name: c.title,
            fields: <String, dynamic>{
              'expense': c.expense,
              'phone': c.phone,
            },
          ))
      .toList(growable: true);

  static DimensionGroup _projectGroup(String type) {
    switch (type) {
      case 'branch':
        return DimensionGroup.branch;
      case 'department':
        return DimensionGroup.subdivision;
      default:
        return DimensionGroup.projects;
    }
  }

  static DimensionGroup _contractorGroup(String type) {
    switch (type) {
      case 'buyer':
        return DimensionGroup.buyers;
      case 'employee':
        return DimensionGroup.employees;
      default:
        return DimensionGroup.suppliers;
    }
  }

  List<Dimension> _box(DimensionType type) =>
      type == DimensionType.project ? _projects : _contractors;

  @override
  Future<List<Dimension>> get({
    required DimensionType type,
    DimensionGroup? group,
    int? id,
    bool includeArchived = false,
  }) async {
    final all = _box(type);
    return all
        .where((d) => group == null || d.group == group)
        .where((d) => id == null || d.id == id)
        .toList(growable: false);
  }

  @override
  Future<List<DimensionSchemaField>> schema({
    required DimensionType type,
    required DimensionGroup group,
  }) async {
    // Тот же набор, что отдаёт `dimensions.schema` для группы group.
    const schema = <String, dynamic>{
      'name': 'Название',
      'phone': 'Телефон',
      'address': 'Адрес',
      'group': 'Группировка',
      'description': 'Примечание',
    };
    return schema.entries
        .map((e) => DimensionSchemaField(name: e.key, label: e.value as String, type: 'text', required: e.key == 'name'))
        .toList(growable: false);
  }

  @override
  Future<int> create(DimensionDraft draft) async {
    final box = _box(draft.type);
    final id = box.isEmpty ? 1 : box.map((d) => d.id).reduce((a, b) => a > b ? a : b) + 1;
    box.add(Dimension(
      id: id,
      type: draft.type,
      group: draft.group,
      name: draft.name,
      fields: draft.fields,
      usageCount: 0,
    ));
    return id;
  }

  @override
  Future<void> update(int id, DimensionDraft draft) async {
    final box = _box(draft.type);
    final index = box.indexWhere((d) => d.id == id);
    if (index < 0) {
      throw const DimensionsException('dimension_not_found', 'Запись не найдена');
    }
    box[index] = Dimension(
      id: id,
      type: draft.type,
      group: draft.group,
      name: draft.name,
      fields: draft.fields,
      usageCount: box[index].usageCount,
    );
  }

  @override
  Future<void> delete(int id) async {
    for (final box in <List<Dimension>>[_projects, _contractors]) {
      box.removeWhere((d) => d.id == id);
    }
  }

  @override
  Future<List<Dimension>> recent({
    required DimensionType type,
    DimensionGroup? group,
    int limit = 10,
  }) async {
    final all = await get(type: type, group: group);
    all.sort((a, b) => b.usage.compareTo(a.usage));
    return all.take(limit).toList(growable: false);
  }

  @override
  Future<void> setForOperation({
    required int operationId,
    int? contractorId,
    int? projectId,
  }) async {
    // В моке привязка нигде не хранится: операции читаются из FinanceStore.
    // Метод вызывается, чтобы экран не проверял режим работы репозитория.
    return;
  }

  @override
  Future<void> clearForOperation(int operationId) async {
    return;
  }
}
