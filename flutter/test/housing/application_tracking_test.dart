import 'package:everything_about_youth/core/design/service_accent.dart';
import 'package:everything_about_youth/core/tracking/application_record.dart';
import 'package:everything_about_youth/features/housing/domain/notice.dart';
import 'package:everything_about_youth/features/housing/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/fixtures.dart';
import '../support/pump_app.dart';

NoticePage _onePage(List<Map<String, dynamic>> items) => NoticePage.fromJson(pageJson(items: items));

Finder get _body => find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;

const _accent = ServiceAccent.housing;

Future<void> _go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await tester.pumpAndSettle();
}

Future<void> _markApplied(WidgetTester tester) async {
  await tester.tap(find.byTooltip(_accent.savedBookmarkTooltip(saved: false)).first);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.widgetWithText(ChoiceChip, '신청 완료'), 200, scrollable: _body);
  await tester.tap(find.widgetWithText(ChoiceChip, '신청 완료'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('신청 상태: 관심에 저장하지 않은 공고는 단계를 고를 수 없다', (tester) async {
    final repo = FakeHousingRepository(pages: [_onePage([summaryJson()])], detail: NoticeDetail.fromJson(detailJson()));
    await pumpApp(tester, repo, location: '/housing/notices/n1');

    await tester.scrollUntilVisible(find.textContaining('관심에 저장하면'), 200, scrollable: _body);
    expect(find.widgetWithText(ChoiceChip, '신청 완료'), findsNothing);
  });

  testWidgets('신청 상태: 서버에서 내려간 비회원 관심 공고는 목록과 기록에서 빠진다', (tester) async {
    final repo = FakeHousingRepository(pages: [_onePage([summaryJson()])]);
    final container = await pumpApp(tester, repo, location: '/housing');
    final housing = container.read(housingContainerProvider);
    await housing.savedNoticeLocalStore.replace(['n1', 'gone']);
    await container
        .read(housingApplicationsProvider.notifier)
        .mark('gone', ApplicationStage.applied, resultDate: '2026-12-20');
    container.invalidate(savedNoticesProvider);

    await _go(tester, '/housing/saved');
    await tester.pumpAndSettle();

    expect(find.text('청년 행복주택 입주자 모집'), findsOneWidget);
    expect(container.read(savedNoticesProvider).value, ['n1']);
    expect(await housing.savedNoticeLocalStore.load(), ['n1']);
    expect(container.read(housingApplicationsProvider), isEmpty);
  });

  testWidgets('신청 상태: 관심을 해제하면 신청 기록도 지운다', (tester) async {
    final repo = FakeHousingRepository(pages: [_onePage([summaryJson()])], detail: NoticeDetail.fromJson(detailJson()));
    final container = await pumpApp(tester, repo, location: '/housing/notices/n1');
    await _markApplied(tester);
    expect(container.read(housingApplicationsProvider).keys, ['n1']);

    await tester.tap(find.byTooltip(_accent.savedBookmarkTooltip(saved: true)).first);
    await tester.pumpAndSettle();
    expect(container.read(housingApplicationsProvider), isEmpty);
    expect(find.widgetWithText(ChoiceChip, '신청 완료'), findsNothing);
  });

  testWidgets('신청 상태: 신청 완료로 바꾸면 당첨자 발표일이 결과일이 되고, 관심 화면과 홈에 결과 대기로 보인다', (tester) async {
    final repo = FakeHousingRepository(pages: [_onePage([summaryJson()])], detail: NoticeDetail.fromJson(detailJson()));
    final container = await pumpApp(tester, repo, location: '/housing/notices/n1');
    await _markApplied(tester);

    expect(container.read(housingApplicationsProvider)['n1']!.resultDate, '2026-11-05');
    expect(find.textContaining('결과 발표일 2026.11.05'), findsOneWidget);

    await _go(tester, '/housing/saved');
    expect(find.text('결과 대기 1'), findsOneWidget);
    expect(find.text('신청 완료 · 발표 2026.11.05'), findsOneWidget);

    await _go(tester, '/');
    expect(find.text('임대주택 · 관심 1건 · 결과 대기 1건'), findsOneWidget);
  });

  testWidgets('신청 상태: 결과가 나오면 결과 나옴 묶음으로 옮긴다', (tester) async {
    final repo = FakeHousingRepository(
      pages: [
        _onePage([summaryJson(), summaryJson(id: 'n2', title: '국민임대 2차')]),
      ],
    );
    final container = await pumpApp(tester, repo, location: '/housing');
    await container.read(housingContainerProvider).savedNoticeLocalStore.replace(['n1', 'n2']);
    container.invalidate(savedNoticesProvider);
    await container.read(housingApplicationsProvider.notifier).mark('n2', ApplicationStage.selected);

    await _go(tester, '/housing/saved');
    expect(find.text('신청 전 1'), findsOneWidget);
    expect(find.text('결과 나옴 1'), findsOneWidget);
    expect(find.text('선정'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('청년 행복주택 입주자 모집')).dy,
      lessThan(tester.getTopLeft(find.text('국민임대 2차')).dy),
    );
  });
}
