import '../../services/api_client.dart';

/// Участник бизнес-аккаунта: владелец (`users`) или дочерний пользователь
/// (`users_multi`). Ролей в БД нет — `role` формирует сервер.
class TeamMember {
  final int id;
  final int? memberId;
  final String login;
  final String name;
  final bool isActive;
  final String role;
  final String? createdAt;
  final String? updatedAt;

  const TeamMember({
    required this.id,
    this.memberId,
    required this.login,
    required this.name,
    required this.isActive,
    required this.role,
    this.createdAt,
    this.updatedAt,
  });

  bool get isOwner => role == 'owner';

  TeamMember copyWith({String? name, bool? isActive}) => TeamMember(
        id: id,
        memberId: memberId,
        login: login,
        name: name ?? this.name,
        isActive: isActive ?? this.isActive,
        role: role,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  factory TeamMember.fromJson(Map<String, dynamic> json) {
    return TeamMember(
      id: _asInt(json['id']) ?? 0,
      memberId: _asInt(json['member_id']),
      login: json['login']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      isActive: _asBool(json['is_active']),
      role: json['role']?.toString() == 'owner' ? 'owner' : 'member',
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
    );
  }

  static int? _asInt(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static bool _asBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final s = value?.toString().toLowerCase();
    return s == 'true' || s == '1';
  }
}

class TeamResult {
  final List<TeamMember> members;
  final int count;
  final int? maxMembers;
  final bool available;
  final int tariffId;

  const TeamResult({
    this.members = const <TeamMember>[],
    this.count = 0,
    this.maxMembers,
    this.available = true,
    this.tariffId = 0,
  });

  factory TeamResult.fromJson(Map<String, dynamic> json) {
    final orgs = json['orgs'];
    if (orgs is! Map) return const TeamResult();
    final members = <TeamMember>[];
    final raw = orgs['members'];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          members.add(TeamMember.fromJson(item.cast<String, dynamic>()));
        }
      }
    }
    return TeamResult(
      members: members,
      count: _asInt(orgs['count']) ?? members.where((m) => !m.isOwner).length,
      maxMembers: _asInt(orgs['max_members']),
      available: orgs['available'] != false,
      tariffId: _asInt(orgs['tariff_id']) ?? 0,
    );
  }

  static int? _asInt(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}

class OrgsException implements Exception {
  final String code;
  final String message;

  const OrgsException(this.code, this.message);

  @override
  String toString() => 'OrgsException($code): $message';
}

/// `orgs.members.get` — read-only список команды.
///
/// Сервер — единственный источник данных; приложение не выдумывает участников.
class OrgsApiRepository {
  final ApiClient _api;

  OrgsApiRepository(this._api);

  Future<TeamResult> getMembers() async {
    try {
      final json = await _api.get(
        'orgs.members.get',
        timeout: const Duration(seconds: 30),
      );
      return TeamResult.fromJson(json);
    } on ApiException catch (e) {
      throw OrgsException(e.code, e.message);
    } catch (e) {
      throw OrgsException('offline', e.toString());
    }
  }

  Future<int> createMember({
    required String login,
    required String name,
    required String password,
  }) async {
    final ids = await _mutate('orgs.members.post', <Map<String, dynamic>>[
      <String, dynamic>{'login': login, 'name': name, 'password': password},
    ]);
    if (ids.isEmpty) {
      throw const OrgsException('EMPTY_RESPONSE', 'orgs.members.post вернул пустой ответ');
    }
    return ids.first;
  }

  Future<void> updateMember(
    int memberId, {
    String? name,
    String? password,
  }) async {
    await _mutate('orgs.members.set', <Map<String, dynamic>>[
      <String, dynamic>{
        'member_id': memberId,
        if (name != null) 'name': name,
        if (password != null) 'password': password,
      },
    ]);
  }

  Future<void> setActive(int memberId, bool active) async {
    await _mutate(
      active ? 'orgs.members.activate' : 'orgs.members.deactivate',
      <Map<String, dynamic>>[<String, dynamic>{'member_id': memberId}],
    );
  }

  Future<void> deleteMember(int memberId) async {
    await _mutate(
      'orgs.members.delete',
      <Map<String, dynamic>>[<String, dynamic>{'member_id': memberId}],
    );
  }

  Future<List<int>> _mutate(
    String method,
    List<Map<String, dynamic>> members,
  ) async {
    try {
      final json = await _api.post(
        method,
        body: <String, dynamic>{
          'request': <String, dynamic>{
            'request_data': <String, dynamic>{'members': members},
          },
        },
      );
      final orgs = json['orgs'];
      if (orgs is! Map) return const <int>[];
      final raw = orgs['members'];
      if (raw is! List) return const <int>[];
      final ids = <int>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final value = item['member_id'] ?? item['id'];
        final id = value is num
            ? value.toInt()
            : (value is String ? int.tryParse(value) : null);
        if (id != null) ids.add(id);
      }
      return ids;
    } on ApiException catch (e) {
      throw OrgsException(e.code, e.message);
    } on OrgsException {
      rethrow;
    } catch (e) {
      throw OrgsException('offline', e.toString());
    }
  }
}
