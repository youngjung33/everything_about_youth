import 'package:flutter/foundation.dart';

import 'app_env.dart';

/// 앱이 카탈로그를 어디서 읽는지.
enum DataMode {
  /// 기존 Next 서버 API.
  server,

  /// 서버 없이 기기와 기관 주소만 사용.
  local,
}

/// 앱 실행 설정.
///
/// - API 서버: `--dart-define=API_BASE_URL=https://api.example.com`
/// - 환경 이름: `--dart-define=APP_ENV=dev|stage|prod` (release 에서 필수)
/// - 데이터 모드: `--dart-define=DATA_MODE=server|local` (기본 server)
///
/// 지정하지 않으면 개발용 기본값을 쓴다. (웹/iOS 시뮬레이터: localhost, Android 에뮬레이터: 10.0.2.2)
class AppConfig {
  const AppConfig({required this.apiBaseUrl, required this.env, this.dataMode = DataMode.server});

  final String apiBaseUrl; // apiBaseUrl
  final AppEnv env; // env
  final DataMode dataMode; // server | local

  /// 서버 없이 카탈로그를 읽는 모드인가
  bool get isLocal => dataMode == DataMode.local;

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String _appEnv = String.fromEnvironment('APP_ENV');
  static const String _dataMode = String.fromEnvironment('DATA_MODE');

  factory AppConfig.fromEnvironment() {
    return AppConfig.resolve(
      apiBaseUrlRaw: _envBaseUrl,
      appEnvRaw: _appEnv,
      dataModeRaw: _dataMode,
      releaseMode: kReleaseMode,
    );
  }

  @visibleForTesting
  factory AppConfig.resolve({
    required String apiBaseUrlRaw,
    required String appEnvRaw,
    String dataModeRaw = '',
    required bool releaseMode,
  }) {
    final env = AppEnv.parse(appEnvRaw, releaseMode: releaseMode);
    final dataMode = parseDataMode(dataModeRaw);
    final explicit = apiBaseUrlRaw.trim();
    if (dataMode == DataMode.server && releaseMode && explicit.isEmpty) {
      throw StateError('release 빌드에는 --dart-define=API_BASE_URL=https://api.example.com 가 필요합니다.');
    }
    return AppConfig(
      apiBaseUrl: normalizeBaseUrl(explicit.isNotEmpty ? explicit : _defaultBaseUrl()),
      env: env,
      dataMode: dataMode,
    );
  }

  /// 빈 값은 server. 그 밖의 모르는 값은 실패한다.
  static DataMode parseDataMode(String raw) {
    final value = raw.trim().toLowerCase();
    if (value.isEmpty || value == 'server') return DataMode.server;
    if (value == 'local') return DataMode.local;
    throw StateError('DATA_MODE 값이 올바르지 않습니다: "$raw" (server, local)');
  }

  /// 끝의 `/` 를 제거한다.
  static String normalizeBaseUrl(String url) {
    var result = url.trim();
    while (result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    return result;
  }

  static String _defaultBaseUrl() {
    if (kIsWeb) return 'http://localhost:3000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }
}
