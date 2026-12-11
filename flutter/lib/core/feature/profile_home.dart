import 'package:meta/meta.dart';

/// 한 서비스가 홈에 넘기는 내 조건 입력 여부.
@immutable
class ProfileHomeSnapshot {
  const ProfileHomeSnapshot({
    this.empty = false,
    this.route,
    this.section = '',
    this.active = false,
  });

  final bool empty; // 내 조건이 비어 있음
  final String? route; // 내 조건 화면 경로
  final String section; // 서비스 이름
  final bool active; // 내 조건 화면이 있는 서비스
}

/// 홈의 내 조건 안내 한 줄. 이미 입력했거나 서비스 이름이 비면 빈 문자열.
String profileHomeLabel({required String section, required bool empty}) {
  final name = section.trim();
  if (!empty || name.isEmpty) return '';
  return '$name · 내 조건 입력하면 가능 여부를 볼 수 있어요';
}
