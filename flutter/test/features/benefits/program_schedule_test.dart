import 'package:everything_about_youth/features/benefits/domain/benefit_program.dart';
import 'package:everything_about_youth/features/benefits/domain/program_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

ProgramSummary _program({required String id, String? start, String? end}) => ProgramSummary(
  id: id,
  title: id,
  organization: '서울시',
  categoryId: 'housing',
  categoryLabel: '주거',
  tags: const [],
  status: ProgramStatus.open,
  statusLabel: '신청중',
  regionLabel: '서울',
  regions: const [],
  sourceLabels: const [],
  applicationStart: start,
  applicationEnd: end,
);

void main() {
  test('오늘 날짜가 잘못되면 마감일 없는 목록은 비어 있다', () {
    expect(programsWithoutDeadline(today: '어제', notices: [_program(id: 'a')]), isEmpty);
  });

  test('마감일이 있으면 마감일 없는 목록에서 뺀다', () {
    expect(
      programsWithoutDeadline(today: '2026-10-12', notices: [_program(id: 'a', end: '2026-12-31')]),
      isEmpty,
    );
  });

  test('시작 전이고 마감일이 없는 항목은 목록에서 뺀다', () {
    expect(
      programsWithoutDeadline(today: '2026-10-12', notices: [_program(id: 'a', start: '2026-11-01')]),
      isEmpty,
    );
  });

  test('마감일을 받지 못한 항목만 남긴다', () {
    final undated = programsWithoutDeadline(
      today: '2026-10-12',
      notices: [_program(id: 'open', start: '2026-01-01'), _program(id: 'dated', end: '2026-12-31')],
    );
    expect(undated.map((item) => item.id), ['open']);
  });

  test('이번 주 접수 마감·시작을 날짜순으로 모은다', () {
    final events = buildProgramSchedule(
      today: '2026-10-12',
      mode: ScheduleRangeMode.week,
      notices: [
        _program(id: 'a', end: '2026-10-14'),
        _program(id: 'b', start: '2026-10-12'),
      ],
    );
    expect(events, hasLength(2));
    expect(events.first.date, '2026-10-12');
    expect(events.first.kind, ScheduleEventKind.applicationStart);
    expect(events.last.kind, ScheduleEventKind.applicationEnd);
  });

  test('범위 밖 날짜는 제외한다', () {
    final events = buildProgramSchedule(
      today: '2026-10-12',
      mode: ScheduleRangeMode.week,
      notices: [_program(id: 'a', end: '2026-10-25')],
    );
    expect(events, isEmpty);
  });
}
