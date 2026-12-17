import '../../services/api_client.dart';

/// Результат серверного отчёта `dimensions.report`.
class BusinessReportResult {
  final String type;
  final String dimension;
  final String? dateFrom;
  final String? dateTo;
  final List<Map<String, dynamic>> rows;
  final String? csv;

  const BusinessReportResult({
    required this.type,
    required this.dimension,
    this.dateFrom,
    this.dateTo,
    this.rows = const <Map<String, dynamic>>[],
    this.csv,
  });

  factory BusinessReportResult.fromJson(Map<String, dynamic> json) {
    final report = json['report'];
    if (report is! Map) {
      return const BusinessReportResult(type: '', dimension: '');
    }
    final rawRows = report['rows'];
    final rows = <Map<String, dynamic>>[];
    if (rawRows is List) {
      for (final item in rawRows) {
        if (item is Map) rows.add(item.cast<String, dynamic>());
      }
    }
    return BusinessReportResult(
      type: report['type']?.toString() ?? '',
      dimension: report['dimension']?.toString() ?? '',
      dateFrom: report['date_from']?.toString(),
      dateTo: report['date_to']?.toString(),
      rows: rows,
      csv: report['csv']?.toString(),
    );
  }
}

class ReportsException implements Exception {
  final String code;
  final String message;
  const ReportsException(this.code, this.message);

  @override
  String toString() => 'ReportsException($code): $message';
}

/// Клиент серверных отчётов по разрезам (R1–R12, кроме R6/R9).
///
/// сервер делает агрегацию, приложение только показывает результат.
class ReportsApiRepository {
  final ApiClient _api;

  ReportsApiRepository(this._api);

  Future<BusinessReportResult> getReport({
    required String type,
    required String dimension,
    String? group,
    DateTime? from,
    DateTime? to,
    List<int>? tagIds,
  }) async {
    try {
      final json = await _api.get(
        'dimensions.report',
        params: _params(type, dimension, from, to, tagIds, group: group),
        timeout: const Duration(seconds: 30),
      );
      return BusinessReportResult.fromJson(json);
    } on ApiException catch (e) {
      throw ReportsException(e.code, e.message);
    } catch (e) {
      throw ReportsException('offline', e.toString());
    }
  }

  Future<String> getCsv({
    required String type,
    required String dimension,
    String? group,
    DateTime? from,
    DateTime? to,
    List<int>? tagIds,
  }) async {
    try {
      final json = await _api.get(
        'dimensions.report.csv',
        params: _params(type, dimension, from, to, tagIds, group: group),
        timeout: const Duration(seconds: 30),
      );
      return BusinessReportResult.fromJson(json).csv ?? '';
    } on ApiException catch (e) {
      throw ReportsException(e.code, e.message);
    } catch (e) {
      throw ReportsException('offline', e.toString());
    }
  }

  Map<String, String> _params(
    String type,
    String dimension,
    DateTime? from,
    DateTime? to,
    List<int>? tagIds, {
    String? group,
  }) {
    return <String, String>{
      'type': type,
      'dimension': dimension,
      if (group != null && group.isNotEmpty) 'group': group,
      if (from != null) 'date_from': _date(from),
      if (to != null) 'date_to': _date(to),
      if (tagIds != null && tagIds.isNotEmpty)
        'drill_tag_ids': tagIds.map((id) => id.toString()).join(','),
    };
  }

  static String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
