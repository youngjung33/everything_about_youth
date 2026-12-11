import 'package:meta/meta.dart';

/// 홈에서 바로 열 최근 본 한 줄.
@immutable
class RecentHomeItem {
  const RecentHomeItem({required this.title, required this.route});

  final String title; // 제목
  final String route; // 상세 경로
}

/// 한 서비스가 홈에 넘기는 최근 본 건수.
@immutable
class RecentHomeSnapshot {
  const RecentHomeSnapshot({
    this.count = 0,
    this.route,
    this.section = '',
    this.active = false,
    this.items = const [],
  });

  final int count; // 최근 본 건수
  final String? route; // 서비스 목록 경로
  final String section; // 서비스 이름
  final bool active; // 최근 본을 쓰는 서비스
  final List<RecentHomeItem> items; // 홈에 바로 열 최근 항목
}

/// 홈의 최근 본 한 줄. 건수가 없거나 서비스 이름이 비면 빈 문자열.
String recentHomeLabel({required String section, required int count}) {
  final name = section.trim();
  if (count <= 0 || name.isEmpty) return '';
  return '$name · 최근 본 $count건';
}
