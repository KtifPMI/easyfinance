import '../utils/currency_utils.dart';

class Operation {
  final String id;
  final String type;
  final double amount;
  final double? transferAmount;
  final String currency;
  final String date;
  final String accountId;
  final String? toAccountId;
  final String? categoryId;
  final String? comment;
  final String? tags;
  final bool isDeleted;
  final bool isPending;
  final String? clientId;
  final String? updatedAt;
  /// 0 — владелец аккаунта, >0 — id сотрудника.
  final int multiId;

  /// Разрезы операции: приходят из `operations.get` полями `contractor` /
  /// `project` (этап 1 бизнес-API). `null`, пока привязки нет.
  final DimensionLink? dimensions;

  Operation({
    required this.id,
    required this.type,
    required this.amount,
    this.transferAmount,
    this.currency = 'RUB',
    required this.date,
    required this.accountId,
    this.toAccountId,
    this.categoryId,
    this.comment,
    this.tags,
    this.isDeleted = false,
    this.isPending = false,
    this.clientId,
    this.updatedAt,
    this.multiId = 0,
    this.dimensions,
  });

  Operation copyWith({
    String? id,
    String? comment,
    bool? isDeleted,
    String? tags,
    bool? isPending,
    double? transferAmount,
    String? clientId,
    String? categoryId,
    String? updatedAt,
    int? multiId,
    DimensionLink? dimensions,
  }) =>
      Operation(
        id: id ?? this.id,
        type: type,
        amount: amount,
        transferAmount: transferAmount ?? this.transferAmount,
        currency: currency,
        date: date,
        accountId: accountId,
        toAccountId: toAccountId,
        categoryId: categoryId ?? this.categoryId,
        comment: comment ?? this.comment,
        tags: tags ?? this.tags,
        isDeleted: isDeleted ?? this.isDeleted,
        isPending: isPending ?? this.isPending,
        clientId: clientId ?? this.clientId,
        updatedAt: updatedAt ?? this.updatedAt,
        multiId: multiId ?? this.multiId,
        dimensions: dimensions ?? this.dimensions,
      );

  Map<String, dynamic> toJson() => {
    'id': id, 'type': type, 'amount': amount,
    if (transferAmount != null) 'transfer_amount': transferAmount,
    'currency': currency,
    'date': date, 'account_id': accountId,
    'to_account_id': toAccountId, 'category_id': categoryId,
    'comment': comment, 'tags': tags, 'is_deleted': isDeleted, 'is_pending': isPending,
    'updated_at': updatedAt, 'multi_id': multiId,
    if (dimensions != null) 'dimensions': dimensions!.toJson(),
    if (clientId != null) 'client_id': clientId,
  };

  factory Operation.fromLocalJson(Map<String, dynamic> json) => Operation(
    id: json['id']?.toString() ?? '',
    type: _parseOpType(json['type']),
    amount: (json['amount'] as num?)?.toDouble() ?? 0,
    transferAmount: (json['transfer_amount'] as num?)?.toDouble(),
    currency: json['currency']?.toString() ?? 'RUB',
    date: json['date']?.toString() ?? '',
    accountId: json['account_id']?.toString() ?? '',
    toAccountId: json['to_account_id']?.toString(),
    categoryId: json['category_id']?.toString(),
    comment: json['comment']?.toString(),
    tags: json['tags']?.toString(),
    isDeleted: json['is_deleted'] == true,
    isPending: json['is_pending'] == true,
    clientId: json['client_id']?.toString(),
    updatedAt: json['updated_at'] == null ? null : json['updated_at'].toString().replaceFirst(' ', 'T'),
    multiId: int.tryParse(json['multi_id']?.toString() ?? '0') ?? 0,
    dimensions: json['dimensions'] is Map
        ? DimensionLink.fromJson(json['dimensions'].cast<String, dynamic>())
        : null,
  );

  factory Operation.fromJson(Map<String, dynamic> json) {
    final dateStr = json['date']?.toString() ?? '';
    final timeStr = json['time']?.toString() ?? '00:00:00';
    final dateTimeStr = dateStr.contains('T') ? dateStr : '${dateStr}T$timeStr';
    final transferRaw = json['transfer_amount'] ?? json['transfer_sum'];
    return Operation(
      id: json['id']?.toString() ?? '',
      type: _parseOpType(json['type']),
      amount: _parseAmount(json['amount']?.toString() ?? json['sum']?.toString() ?? '0'),
      transferAmount: transferRaw != null ? _parseAmount(transferRaw.toString()) : null,
      currency: currencyIdToCode[json['currency_id']?.toString()] ?? json['currency_code']?.toString() ?? 'RUB',
      date: dateTimeStr,
      accountId: json['account_id']?.toString() ?? '',
      toAccountId: json['to_account_id']?.toString() ?? json['transfer_account_id']?.toString(),
      categoryId: json['category_id']?.toString(),
      comment: json['comment']?.toString(),
      tags: json['tags']?.toString(),
      isDeleted: json['deleted_at'] != null || json['state']?.toString() == '2',
      clientId: json['client_id']?.toString(),
      updatedAt: (json['updated_at']?.toString() ?? json['changed_at']?.toString())?.replaceFirst(' ', 'T'),
      multiId: int.tryParse(json['multi_id']?.toString() ?? '0') ?? 0,
      dimensions: DimensionLink.fromJson(json),
    );
  }

  static String _parseOpType(dynamic type) {
    if (type is String) {
      if (type == '0') return 'expense';
      if (type == '1') return 'income';
      if (type == '2') return 'transfer';
      if (type == '-1') return 'expense';
      if (type == 'expense' || type == 'income' || type == 'transfer') return type;
      return 'expense';
    }
    if (type is int) return type == 0 ? 'expense' : type == 1 ? 'income' : 'transfer';
    return 'expense';
  }

  static double _parseAmount(String amount) {
    final v = double.tryParse(amount) ?? 0;
    return v.abs();
  }
}

/// Разрезы операции, приходящие от `operations.get` (этап 1 бизнес-API).
/// Пока сервер их не отдаёт — все поля `null`, это нормально.
class DimensionLink {
  final int? contractorId;
  final String? contractorName;
  final int? projectId;
  final String? projectName;

  const DimensionLink({this.contractorId, this.contractorName, this.projectId, this.projectName});

  factory DimensionLink.fromJson(Map<String, dynamic> json) {
    final contractor = json['contractor'] as Map<String, dynamic>?;
    final project = json['project'] as Map<String, dynamic>?;
    if (contractor == null && project == null) return const DimensionLink();
    int? asInt(dynamic v) => v is int ? v : (v is String ? int.tryParse(v) : null);
    return DimensionLink(
      contractorId: asInt(contractor?['id']),
      contractorName: contractor?['name']?.toString(),
      projectId: asInt(project?['id']),
      projectName: project?['name']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        if (contractorId != null)
          'contractor': {'id': contractorId, 'name': contractorName},
        if (projectId != null)
          'project': {'id': projectId, 'name': projectName},
      };
}
