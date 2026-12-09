import '../checklist_progress.dart';

/// 가이드별 체크리스트 진행 기기 저장 포트. 구현은 data 레이어.
abstract interface class ChecklistProgressStore {
  /// 넘치면 단계를 가장 적게 끝낸 가이드부터 버린다.
  static const maxCount = 100;

  Map<String, ChecklistProgress> get current;
  bool get isLoaded;

  /// 없거나 읽을 수 없으면 빈 맵. 던지지 않는다.
  Future<Map<String, ChecklistProgress>> load();

  /// [progress] 가 null 이거나 비어 있으면 그 가이드 기록을 지운다.
  Future<void> put(String guideId, ChecklistProgress? progress);
}
