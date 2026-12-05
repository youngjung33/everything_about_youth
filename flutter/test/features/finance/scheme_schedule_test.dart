import 'package:everything_about_youth/features/finance/domain/finance_scheme.dart';
import 'package:everything_about_youth/features/finance/domain/scheme_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

SchemeSummary _program({required String id, String? start, String? end}) => SchemeSummary(
  id: id,
  title: id,
  organization: '서울시',
  productTypeId: 'housing',
  categoryLabel: '주거',
  tags: const [],
  status: SchemeStatus.open,
  statusLabel: '신청중',
  regionLabel: '서울',
  regions: const [],
  sourceLabels: const [],
  applicationStart: start,
  applicationEnd: end,
);

void main() {
  test('오늘 날짜가 잘못되면 상시 목록은 비어 있다', () {
    final standing = standingSchemes(
      today: '어제',
      notices: [_program(id: 'a')],
    );
    expect(standing, isEmpty);
  });

  test('마감일이 있으면 상시 목록에서 뺀다', () {
    final standing = standingSchemes(
      today: '2026-10-12',
      notices: [_program(id: 'a', start: '2026-01-01', end: '2026-12-31')],
    );
    expect(standing, isEmpty);
  });

  test('시작 전이고 마감이 없는 제도는 상시에서 뺀다', () {
    final standing = standingSchemes(
      today: '2026-10-12',
      notices: [_program(id: 'a', start: '2026-11-01')],
    );
    expect(standing, isEmpty);
  });

  test('마감일이 없는 진행 중 제도는 상시로 남긴다', () {
    final standing = standingSchemes(
      today: '2026-10-12',
      notices: [
        _program(id: 'dream', start: '2024-02-21'),
        _program(id: 'always'),
      ],
    );
    expect(standing.map((e) => e.id), ['dream', 'always']);
  });

  test('오늘 날짜가 잘못되면 상시 건수는 0이다', () {
    expect(standingSchemeCount(today: '어제', notices: [_program(id: 'a')]), 0);
  });

  test('마감일이 있으면 상시 건수에서 뺀다', () {
    expect(
      standingSchemeCount(today: '2026-10-12', notices: [_program(id: 'a', start: '2026-01-01', end: '2026-12-31')]),
      0,
    );
  });

  test('마감일이 없는 진행 중 제도를 상시 건수로 센다', () {
    expect(
      standingSchemeCount(
        today: '2026-10-12',
        notices: [_program(id: 'dream', start: '2024-02-21'), _program(id: 'dated', end: '2026-12-31')],
      ),
      1,
    );
  });

  test('이번 주 접수 마감·시작을 날짜순으로 모은다', () {
    final events = buildSchemeSchedule(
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
    final events = buildSchemeSchedule(
      today: '2026-10-12',
      mode: ScheduleRangeMode.week,
      notices: [_program(id: 'a', end: '2026-10-25')],
    );
    expect(events, isEmpty);
  });
}
