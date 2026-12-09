import 'package:everything_about_youth/features/jobs/domain/job_posting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/jobs_fixtures.dart';
import '../support/pump_jobs_app.dart';

PostingPage _page(List<Map<String, dynamic>> items) => PostingPage.fromJson(postingPageJson(items: items));

Map<String, dynamic> _withConditions(Map<String, dynamic> json) => {
  ...json,
  'tags': ['고용24', '신입'],
  'careerLevel': 'newcomer',
  'careerLabel': '신입',
  'educationLevel': 'any',
  'educationLabel': '학력 무관',
  'payLabel': '연봉 3,400만원',
};

void main() {
  testWidgets('조건: 경력·학력·급여가 없는 공고는 배지와 급여 칸을 그리지 않는다', (tester) async {
    await pumpJobsApp(tester, FakeJobsRepository(pages: [_page([postingSummaryJson()])]), location: '/jobs');
    expect(find.text('청년 인턴 채용'), findsOneWidget);
    expect(find.text('급여'), findsNothing);
    expect(find.text('학력 무관'), findsOneWidget);
    expect(find.text('고용24 공고만 경력·학력 조건이 있어, 켜면 다른 출처 공고는 빠집니다.'), findsNothing);
  });

  testWidgets('조건: 카드에 경력·학력 배지와 급여가 보이고, 같은 태그는 한 번만 보인다', (tester) async {
    await pumpJobsApp(
      tester,
      FakeJobsRepository(pages: [_page([_withConditions(postingSummaryJson())])]),
      location: '/jobs',
    );
    final card = find.byType(Card);
    expect(find.descendant(of: card, matching: find.text('신입')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('학력 무관')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('고용24')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('급여')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('연봉 3,400만원')), findsOneWidget);
  });

  testWidgets('조건 필터: 신입 가능·학력 무관을 켜고 검색하면 조건 쿼리로 다시 찾는다', (tester) async {
    final repo = FakeJobsRepository(pages: [_page([postingSummaryJson()]), _page([postingSummaryJson()])]);
    await pumpJobsApp(tester, repo, location: '/jobs', size: const Size(1200, 1800));

    await tester.tap(find.widgetWithText(FilterChip, '신입 가능'));
    await tester.tap(find.widgetWithText(FilterChip, '학력 무관'));
    await tester.pumpAndSettle();
    expect(find.text('고용24 공고만 경력·학력 조건이 있어, 켜면 다른 출처 공고는 빠집니다.'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '검색'));
    await tester.pumpAndSettle();
    final filters = repo.searchCalls.last.filters;
    expect(filters.newcomerOk, isTrue);
    expect(filters.anyEducation, isTrue);
    expect(filters.toQuery()['career'], ['newcomer', 'any']);
  });

  testWidgets('조건 상세: 공고 개요에 경력·학력·급여가 보인다', (tester) async {
    final repo = FakeJobsRepository(
      pages: [_page([postingSummaryJson()])],
      detail: PostingDetail.fromJson(_withConditions(postingDetailJson())),
    );
    await pumpJobsApp(tester, repo, location: '/jobs/postings/b1', size: const Size(1200, 1800));
    expect(find.text('경력'), findsOneWidget);
    expect(find.text('학력'), findsOneWidget);
    expect(find.text('연봉 3,400만원'), findsOneWidget);
  });
}
