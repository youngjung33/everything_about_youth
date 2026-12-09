import 'package:everything_about_youth/core/feature/saved_home.dart';
import 'package:everything_about_youth/core/tracking/application_record.dart';
import 'package:everything_about_youth/core/tracking/application_reminders.dart';
import 'package:flutter_test/flutter_test.dart';

const _applied = ApplicationRecord(stage: ApplicationStage.applied, updatedOn: '2026-12-01', resultDate: '2026-12-20');
const _selected = ApplicationRecord(stage: ApplicationStage.selected, updatedOn: '2026-12-02');
const _rejected = ApplicationRecord(stage: ApplicationStage.rejected, updatedOn: '2026-12-03');

void main() {
  group('신청 기록 형식', () {
    test('잘못된 단계·날짜·형식이면 기록으로 읽지 않는다', () {
      expect(ApplicationRecord.fromJson(null), isNull);
      expect(ApplicationRecord.fromJson('applied'), isNull);
      expect(ApplicationRecord.fromJson({'stage': 'won', 'updatedOn': '2026-12-01'}), isNull);
      expect(ApplicationRecord.fromJson({'stage': 'applied'}), isNull);
      expect(ApplicationRecord.fromJson({'stage': 'applied', 'updatedOn': '2026-13-01'}), isNull);
      expect(
        ApplicationRecord.fromJson({'stage': 'applied', 'updatedOn': '2026-12-01', 'resultDate': '2026-02-30'}),
        isNull,
      );
      expect(ApplicationRecord.fromJson({'stage': 'applied', 'updatedOn': '2026-12-01', 'resultDate': 20261220}), isNull);
    });

    test('없는 날짜·자릿수가 틀린 날짜는 YYYY-MM-DD 가 아니다', () {
      expect(isIsoDate('2026-02-30'), isFalse);
      expect(isIsoDate('2026-2-3'), isFalse);
      expect(isIsoDate('20261201'), isFalse);
      expect(isIsoDate(''), isFalse);
    });

    test('저장했다 읽으면 같은 기록이다', () {
      expect(ApplicationRecord.fromJson(_applied.toJson()), _applied);
      expect(ApplicationRecord.fromJson(_selected.toJson()), _selected);
      expect(_selected.toJson().containsKey('resultDate'), isFalse);
      expect(isoDateOf(DateTime(2026, 3, 7)), '2026-03-07');
    });
  });

  group('관심 묶음', () {
    test('관심이 비어 있으면 묶음도 없다', () {
      expect(groupSavedByStage<String>(const [], idOf: (id) => id, records: const {'a': _applied}), isEmpty);
    });

    test('기록 없는 항목만 있으면 신청 전 묶음 하나다', () {
      final grouped = groupSavedByStage(const ['a', 'b'], idOf: (id) => id, records: const {});
      expect(grouped.map((g) => g.group), [SavedStageGroup.notApplied]);
      expect(grouped.single.items, ['a', 'b']);
    });

    test('신청 전 → 결과 대기 → 결과 나옴 순으로 묶고 묶음 안 순서는 그대로 둔다', () {
      final grouped = groupSavedByStage(
        const ['done1', 'wait', 'new1', 'done2', 'new2'],
        idOf: (id) => id,
        records: const {'done1': _rejected, 'wait': _applied, 'done2': _selected},
      );
      expect(grouped.map((g) => g.group), SavedStageGroup.values);
      expect(grouped[0].items, ['new1', 'new2']);
      expect(grouped[1].items, ['wait']);
      expect(grouped[2].items, ['done1', 'done2']);
    });

    test('결과 대기는 관심에 남아 있는 신청 완료만 센다', () {
      expect(waitingResultCount(const [], const {'a': _applied}), 0);
      expect(waitingResultCount(const ['a', 'b', 'c'], const {'a': _applied, 'b': _selected, 'gone': _applied}), 1);
    });
  });

  group('관심 알림 대상', () {
    test('결과가 나온 항목은 알림을 걸지 않는다', () {
      expect(savedReminderTarget(id: 'a', title: '공고', applicationEnd: '2099-01-01', record: _selected), isNull);
      expect(savedReminderTarget(id: 'a', title: '공고', applicationEnd: '2099-01-01', record: _rejected), isNull);
    });

    test('기록이 없으면 접수 알림, 신청 완료면 결과 발표 알림 대상이다', () {
      final fresh = savedReminderTarget(id: 'a', title: '공고', applicationStart: '2099-01-01', applicationEnd: '2099-01-10')!;
      expect(fresh.applied, isFalse);
      expect(fresh.resultDate, isNull);
      expect(fresh.applicationEnd, '2099-01-10');

      final applied = savedReminderTarget(id: 'a', title: '공고', applicationEnd: '2099-01-10', record: _applied)!;
      expect(applied.applied, isTrue);
      expect(applied.resultDate, '2026-12-20');
    });
  });

  group('홈 관심 문구', () {
    test('결과 대기가 없거나 관심보다 많으면 관심 수를 넘지 않는다', () {
      expect(savedHomeLabel(section: '임대주택', count: 2, waitingCount: 0), '임대주택 · 관심 2건');
      expect(savedHomeLabel(section: '임대주택', count: 0, waitingCount: 3), isEmpty);
      expect(savedHomeLabel(section: '임대주택', count: 1, waitingCount: 5), '임대주택 · 관심 1건 · 결과 대기 1건');
    });

    test('결과 대기 건수를 뒤에 붙인다', () {
      expect(savedHomeLabel(section: '임대주택', count: 3, waitingCount: 1), '임대주택 · 관심 3건 · 결과 대기 1건');
    });
  });
}
