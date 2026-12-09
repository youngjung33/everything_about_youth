import 'package:meta/meta.dart';

/// 한 서비스가 홈에 넘기는 관심 건수.
@immutable
class SavedHomeSnapshot {
  const SavedHomeSnapshot({
    this.count = 0,
    this.route,
    this.section = '',
    this.loading = false,
    this.failed = false,
    this.active = false,
    this.waitingCount = 0,
  });

  final int count; // 이 서비스에 저장한 관심 수
  final int waitingCount; // 신청하고 결과를 기다리는 수
  final String? route; // 관심 목록 경로
  final String section; // 서비스 이름
  final bool loading; // 아직 불러오는 중
  final bool failed; // 관심 목록을 읽지 못함
  final bool active; // 관심 화면이 있는 서비스
}

/// 홈의 관심 한 줄. 건수가 없거나 서비스 이름이 비면 빈 문자열.
/// 결과 대기 건수가 있으면 뒤에 붙인다.
String savedHomeLabel({required String section, required int count, int waitingCount = 0}) {
  final name = section.trim();
  if (count <= 0 || name.isEmpty) return '';
  final waiting = waitingCount > 0 ? ' · 결과 대기 ${waitingCount > count ? count : waitingCount}건' : '';
  return '$name · 관심 $count건$waiting';
}
