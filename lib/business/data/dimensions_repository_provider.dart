import '../../services/api_client.dart';
import 'dimensions_api_repository.dart';
import 'dimensions_mock_repository.dart';
import 'dimensions_repository.dart';

/// Демо-сборка бизнес-режима.
///
/// По умолчанию `true`: пока сервер не отдаёт методы `dimensions.*`,
/// приложение продолжает показывать мокап. Включение реальных данных:
///
/// ```bash
/// flutter build apk --dart-define=BUSINESS_MOCK=false
/// ```
const bool kBusinessMockEnabled = bool.fromEnvironment('BUSINESS_MOCK', defaultValue: false);

/// Создаёт репозиторий разрезов в зависимости от режима сборки.
///
/// В `main.dart` вызывается один раз и регистрируется как провайдер:
/// ```dart
/// Provider<DimensionsRepository>.value(value: dimensionsRepository),
/// ```
DimensionsRepository createDimensionsRepository(ApiClient apiClient) =>
    kBusinessMockEnabled ? DimensionsMockRepository() : DimensionsApiRepository(apiClient);
