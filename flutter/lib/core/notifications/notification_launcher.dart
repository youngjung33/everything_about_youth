import 'package:go_router/go_router.dart';

GoRouter? _router;
String? Function(String payload)? _locationForPayload;

/// 알림 탭 시 해당 섹션 상세로 이동한다. [EveryThingAboutYouthApp] 에서 한 번 연결한다.
void bindNotificationNavigation({
  required GoRouter router,
  required String? Function(String payload) locationForPayload,
}) {
  _router = router;
  _locationForPayload = locationForPayload;
}

/// 알림 payload 를 경로로 바꾼 뒤 연다. 경로가 없으면 이동하지 않는다.
void openReminderFromNotification(String payload) {
  final location = _locationForPayload?.call(payload);
  if (location != null && location.isNotEmpty) _router?.push(location);
}
