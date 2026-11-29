import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'deadline_notification_service.dart';

/// 앱 전역 로컬 알림. 섹션은 이 provider 하나만 읽고, [main] 이 초기화된 인스턴스로 덮어쓴다.
final deadlineNotificationServiceProvider = Provider<DeadlineNotificationService>((ref) {
  if (kIsWeb) return NoopDeadlineNotificationService();
  return LocalDeadlineNotificationService();
});
