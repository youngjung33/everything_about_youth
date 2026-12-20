import '../feature/feature_config.dart';
import '../update/update_requirement.dart';

/// 로컬 모드는 서버 기능 플래그를 받지 않는다. 빈 맵이면 서비스 기본값을 쓴다.
class LocalFeatureConfigRemote implements FeatureConfigRemote {
  @override
  Future<Map<String, bool>> fetch() async => const {};
}

/// 로컬 모드는 강제 업데이트를 서버에 묻지 않는다.
class LocalAppUpdateRemote implements AppUpdateRemote {
  @override
  Future<AppUpdateInfo> fetch() async => const AppUpdateInfo(status: UpdateStatus.none);
}
