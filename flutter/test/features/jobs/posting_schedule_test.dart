import 'package:everything_about_youth/features/jobs/domain/job_posting.dart';
import 'package:everything_about_youth/features/jobs/domain/posting_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

PostingSummary _program({required String id, String? start, String? end}) => PostingSummary(
  id: id,
  title: id,
  organization: '서울시',
  hireTypeId: 'housing',
  categoryLabel: '주거',
  tags: const [],
  status: PostingStatus.open,
  statusLabel: '신청중',
  regionLabel: '서울',
  regions: const [],
  sourceLabels: const [],
  applicationStart: start,
  applicationEnd: end,
);

void main() {
  test('오늘 날짜가 잘못되면 마감일 없는 목록은 비어 있다', () {
    expect(postingsWithoutDeadline(today: '어제', notices: [_program(id: 'a')]), isEmpty);
  });

  test('마감일이 있으면 마감일 없는 목록에서 뺀다', () {
    expect(postingsWithoutDeadline(today: '2026-10-12', notices: [_program(id: 'a', end: '2026-12-31')]), isEmpty);
  });

  test('마감일을 받지 못한 채용만 남긴다', () {
    final undated = postingsWithoutDeadline(
      today: '2026-10-12',
      notices: [_program(id: 'open'), _program(id: 'dated', end: '2026-12-31')],
    );
    expect(undated.map((item) => item.id), ['open']);
  });

  test('이번 주 접수 마감·시작을 날짜순으로 모은다', () {
    final events = buildPostingSchedule(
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
    final events = buildPostingSchedule(
      today: '2026-10-12',
      mode: ScheduleRangeMode.week,
      notices: [_program(id: 'a', end: '2026-10-25')],
    );
    expect(events, isEmpty);
  });
}
