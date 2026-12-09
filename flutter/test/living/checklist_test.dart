import 'package:everything_about_youth/features/living/domain/living_guide.dart';
import 'package:everything_about_youth/features/living/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/living_fixtures.dart';
import '../support/pump_living_app.dart';

GuideDetail _detail({List<Map<String, dynamic>>? steps}) => GuideDetail.fromJson({
  ...guideDetailJson(),
  'checklistSteps':
      steps ??
      [
        {'order': 1, 'title': '준비', 'summary': '서류 확인', 'url': null},
        {'order': 2, 'title': '신고', 'summary': '주민센터 방문', 'url': null},
        {'order': 3, 'title': '확인', 'summary': '등본 발급', 'url': null},
      ],
});

Finder get _body => find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;

Future<void> _scrollTo(WidgetTester tester, Finder target) =>
    tester.scrollUntilVisible(target, 200, scrollable: _body);

void main() {
  testWidgets('체크리스트: 단계가 없으면 진행 표시도 없다', (tester) async {
    final repo = FakeLivingRepository(
      pages: [GuidePage.fromJson(guidePageJson(items: [guideSummaryJson()]))],
      detail: _detail(steps: const []),
    );
    await pumpLivingApp(tester, repo, location: '/living/guides/b1');
    expect(find.text('진행 단계'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
  });

  testWidgets('체크리스트: 단계를 체크하면 진행이 남고, 목록 카드에도 보이고, 체크를 풀 수 있다', (tester) async {
    final repo = FakeLivingRepository(
      pages: [GuidePage.fromJson(guidePageJson(items: [guideSummaryJson()]))],
      detail: _detail(),
    );
    final container = await pumpLivingApp(tester, repo, location: '/living/guides/b1', size: const Size(1200, 2400));

    await _scrollTo(tester, find.text('3단계 중 0단계 완료'));
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('3단계 중 1단계 완료'), findsOneWidget);
    expect(container.read(checklistProgressProvider)['b1']!.doneOrders, {1});

    for (final box in tester.widgetList<Checkbox>(find.byType(Checkbox)).skip(1).toList()) {
      box.onChanged!(true);
      await tester.pumpAndSettle();
    }
    expect(find.text('모두 완료'), findsOneWidget);

    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/living');
    await tester.pumpAndSettle();
    expect(find.text('체크리스트 모두 완료'), findsOneWidget);

    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/living/guides/b1');
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('체크 풀기'));
    await tester.tap(find.text('체크 풀기'));
    await tester.pumpAndSettle();
    expect(find.text('3단계 중 0단계 완료'), findsOneWidget);
    expect(container.read(checklistProgressProvider), isEmpty);
  });
}
