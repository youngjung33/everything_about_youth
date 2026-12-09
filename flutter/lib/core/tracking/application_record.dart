import 'package:meta/meta.dart';

/// 관심 항목의 신청 진행 단계. 기록이 없으면 "신청 전"이다.
enum ApplicationStage {
  applied('신청 완료'),
  selected('선정'),
  rejected('미선정');

  const ApplicationStage(this.label);

  final String label; // 화면 표시 이름

  /// 결과가 나온 단계인지
  bool get hasResult => this != ApplicationStage.applied;

  static ApplicationStage? fromCode(Object? code) {
    for (final stage in values) {
      if (stage.name == code) return stage;
    }
    return null;
  }
}

/// 항목 한 건의 신청 기록. 이 기기에만 저장한다.
@immutable
class ApplicationRecord {
  const ApplicationRecord({required this.stage, required this.updatedOn, this.resultDate});

  final ApplicationStage stage; // 진행 단계
  final String updatedOn; // 마지막으로 바꾼 날 (YYYY-MM-DD)
  final String? resultDate; // 결과 발표 예정일 (YYYY-MM-DD). 모르면 null

  /// 저장 형식이 아니거나 날짜가 틀리면 null.
  static ApplicationRecord? fromJson(Object? json) {
    if (json is! Map) return null;
    final stage = ApplicationStage.fromCode(json['stage']);
    final updatedOn = json['updatedOn'];
    final resultDate = json['resultDate'];
    if (stage == null || updatedOn is! String || !isIsoDate(updatedOn)) return null;
    if (resultDate != null && (resultDate is! String || !isIsoDate(resultDate))) return null;
    return ApplicationRecord(stage: stage, updatedOn: updatedOn, resultDate: resultDate as String?);
  }

  Map<String, Object> toJson() => {'stage': stage.name, 'updatedOn': updatedOn, 'resultDate': ?resultDate};

  @override
  bool operator ==(Object other) =>
      other is ApplicationRecord &&
      other.stage == stage &&
      other.updatedOn == updatedOn &&
      other.resultDate == resultDate;

  @override
  int get hashCode => Object.hash(stage, updatedOn, resultDate);
}

/// `YYYY-MM-DD` 이고 실제 있는 날짜인지.
bool isIsoDate(String value) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
  final parsed = DateTime.tryParse(value);
  return parsed != null && isoDateOf(parsed) == value;
}

/// 날짜를 `YYYY-MM-DD` 로 쓴다.
String isoDateOf(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// 관심 화면의 신청 단계 묶음.
enum SavedStageGroup {
  notApplied('신청 전'),
  waiting('결과 대기'),
  done('결과 나옴');

  const SavedStageGroup(this.label);

  final String label; // 묶음 제목
}

/// 기록으로 항목이 들어갈 묶음을 정한다.
SavedStageGroup savedStageGroupOf(ApplicationRecord? record) {
  if (record == null) return SavedStageGroup.notApplied;
  return record.stage.hasResult ? SavedStageGroup.done : SavedStageGroup.waiting;
}

/// 관심 항목을 신청 전 → 결과 대기 → 결과 나옴 순으로 묶는다. 빈 묶음은 뺀다. 묶음 안 순서는 그대로 둔다.
List<({SavedStageGroup group, List<T> items})> groupSavedByStage<T>(
  List<T> items, {
  required String Function(T item) idOf,
  required Map<String, ApplicationRecord> records,
}) {
  final buckets = {for (final group in SavedStageGroup.values) group: <T>[]};
  for (final item in items) {
    buckets[savedStageGroupOf(records[idOf(item)])]!.add(item);
  }
  return [
    for (final group in SavedStageGroup.values)
      if (buckets[group]!.isNotEmpty) (group: group, items: buckets[group]!),
  ];
}

/// 관심 id 중 결과를 기다리는(신청 완료) 건수.
int waitingResultCount(Iterable<String> savedIds, Map<String, ApplicationRecord> records) =>
    savedIds.where((id) => records[id]?.stage == ApplicationStage.applied).length;
