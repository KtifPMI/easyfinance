import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import '../models/story_item.dart';
import 'api_client.dart';

/// Рабочий клиент API новостных историй: использует авторизацию и подпись
/// из ApiClient, без захардкоженных тестовых токенов.
class StoriesService {
  StoriesService(this._api);

  final ApiClient _api;
  String? _appVersion;

  Future<String> _version() async {
    if (_appVersion != null) return _appVersion!;
    try {
      final info = await PackageInfo.fromPlatform();
      _appVersion = info.version;
    } catch (_) {
      _appVersion = '';
    }
    return _appVersion!;
  }

  Future<Uri> _uri(String method, Map<String, String> extra) async {
    if (_api.accessToken == null || _api.userId == null) {
      throw StateError('StoriesService requires authenticated ApiClient');
    }
    final params = <String, String>{
      ...extra,
      'platform': Platform.isIOS ? 'ios' : 'android',
      'app_version': await _version(),
    };
    return _api.buildGetUri(method, params);
  }

  Future<List<StoryItem>> getStories(String locale) async {
    try {
      final uri = await _uri('stories.get', {'locale': locale});
      final resp = await http.get(uri).timeout(const Duration(seconds: 12));
      if (resp.statusCode != 200) return const [];
      final decoded = jsonDecode(resp.body);
      if (decoded is! Map<String, dynamic>) return const [];
      final data = decoded['response']?['response_data'];
      if (data is! List) return const [];
      return data.whereType<Map<String, dynamic>>().map(StoryItem.fromJson).toList();
    } catch (e) {
      debugPrint('STORIES_ERR $e');
      return const [];
    }
  }

  Future<void> view(int storyId, String locale) async {
    try {
      final uri = await _uri('stories.view', {'story_id': '$storyId', 'locale': locale});
      await http.get(uri).timeout(const Duration(seconds: 8));
    } catch (_) {}
  }

  Future<void> click(int storyId, String locale) async {
    try {
      final uri = await _uri('stories.click', {'story_id': '$storyId', 'locale': locale});
      await http.get(uri).timeout(const Duration(seconds: 8));
    } catch (_) {}
  }
}
