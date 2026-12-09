import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'application_record.dart';
import 'application_tracker_store.dart';

/// 서비스별 신청 기록 상태. 서비스는 [store] 만 정해 준다.
abstract class ApplicationTrackerNotifier extends Notifier<Map<String, ApplicationRecord>> {
  bool _edited = false;

  /// 이 서비스의 신청 기록 저장소
  ApplicationTrackerStore get store;

  /// 오늘 날짜. 테스트에서 바꿀 수 있게 따로 둔다.
  DateTime now() => DateTime.now();

  @override
  Map<String, ApplicationRecord> build() {
    final target = store;
    if (!target.isLoaded) {
      target.load().then((loaded) {
        if (!_edited && ref.mounted) state = loaded;
      });
    }
    return target.current;
  }

  /// 단계를 바꾼다. [stage] 가 null 이면 "신청 전"으로 되돌린다.
  /// 결과 단계로 바꿀 때 [resultDate] 를 안 주면 원래 발표일을 그대로 둔다.
  Future<void> mark(String id, ApplicationStage? stage, {String? resultDate}) async {
    if (resultDate != null && !isIsoDate(resultDate)) {
      throw ArgumentError.value(resultDate, 'resultDate', 'YYYY-MM-DD 형식이 아닙니다.');
    }
    final record = stage == null
        ? null
        : ApplicationRecord(stage: stage, updatedOn: isoDateOf(now()), resultDate: resultDate ?? state[id]?.resultDate);
    await _write(id, record);
  }

  /// 결과 발표일만 바꾼다. 기록이 없으면 아무것도 하지 않는다.
  Future<void> setResultDate(String id, String? resultDate) async {
    if (resultDate != null && !isIsoDate(resultDate)) {
      throw ArgumentError.value(resultDate, 'resultDate', 'YYYY-MM-DD 형식이 아닙니다.');
    }
    final current = state[id];
    if (current == null) return;
    await _write(id, ApplicationRecord(stage: current.stage, updatedOn: isoDateOf(now()), resultDate: resultDate));
  }

  /// 관심에서 뺀 항목의 기록을 지운다.
  Future<void> forget(String id) async {
    if (!state.containsKey(id)) return;
    await _write(id, null);
  }

  Future<void> _write(String id, ApplicationRecord? record) async {
    _edited = true;
    state = withApplicationRecord(state, id, record);
    await store.put(id, record);
    if (ref.mounted) state = store.current;
  }
}
