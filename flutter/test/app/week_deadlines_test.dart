import 'package:everything_about_youth/core/feature/week_deadline.dart';
import 'package:everything_about_youth/features/housing/domain/notice.dart';
import 'package:everything_about_youth/features/housing/presentation/housing_week_deadlines.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

void main() {
  group('이번 주 마감', () {
    test('제목이 없는 줄은 버린다', () {
      final merged = mergeWeekDeadlines(const [
        WeekDeadline(date: '2026-10-13', kindLabel: '접수 마감', title: '  ', route: '/housing/notices/a', section: '임대주택'),
      ]);
      expect(merged, isEmpty);
    });

    test('날짜가 없는 줄은 버린다', () {
      final merged = mergeWeekDeadlines(const [
        WeekDeadline(date: '', kindLabel: '접수 마감', title: '공고', route: '/housing/notices/a', section: '임대주택'),
      ]);
      expect(merged, isEmpty);
    });

    test('오늘 날짜가 잘못되면 임대주택 마감은 비어 있다', () {
      final items = housingWeekDeadlines(
        today: '어제',
        items: [NoticeSummary.fromJson(summaryJson())],
        section: '임대주택',
      );
      expect(items, isEmpty);
    });

    test('이번 주 마감을 날짜순으로 모은다', () {
      final merged = mergeWeekDeadlines(const [
        WeekDeadline(date: '2026-10-16', kindLabel: '접수 마감', title: '나중', route: '/b', section: '일자리'),
        WeekDeadline(date: '2026-10-13', kindLabel: '접수 시작', title: '먼저', route: '/a', section: '임대주택'),
      ]);
      expect(merged.map((item) => item.title), ['먼저', '나중']);

      final housingItems = housingWeekDeadlines(
        today: '2026-10-13',
        items: [NoticeSummary.fromJson(summaryJson(id: 'n1'))],
        section: '임대주택',
      );
      expect(housingItems, hasLength(1));
      expect(housingItems.single.kindLabel, '접수 마감');
      expect(housingItems.single.route, '/housing/notices/n1');
      expect(housingItems.single.section, '임대주택');
    });
  });
}
