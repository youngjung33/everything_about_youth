import 'package:everything_about_youth/core/feature/saved_home.dart';
import 'package:everything_about_youth/core/feature/week_deadline.dart';
import 'package:everything_about_youth/features/housing/domain/notice.dart';
import 'package:everything_about_youth/features/housing/presentation/housing_week_deadlines.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

void main() {
  group('이번 주 마감', () {
    test('건수가 없으면 관심 줄을 거절한다', () {
      expect(savedHomeLabel(section: '임대주택', count: 0), isEmpty);
      expect(savedHomeLabel(section: '  ', count: 2), isEmpty);
    });

    test('건수가 없으면 마감일 없음 줄을 거절한다', () {
      expect(undatedHomeLabel(section: '청년 혜택', count: 0), isEmpty);
      expect(standingHomeLabel(section: '', count: 3), isEmpty);
    });

    test('관심과 마감일 없음을 서비스 이름으로 보여 준다', () {
      expect(savedHomeLabel(section: '임대주택', count: 2), '임대주택 · 관심 2건');
      expect(undatedHomeLabel(section: '청년 혜택', count: 4), '청년 혜택 · 마감일 없음 4건');
      expect(standingHomeLabel(section: '청년 주거·자금', count: 1), '청년 주거·자금 · 상시 신청 1건');
    });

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
