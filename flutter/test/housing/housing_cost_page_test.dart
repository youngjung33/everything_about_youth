import 'package:everything_about_youth/features/housing/domain/applicant_profile.dart';
import 'package:everything_about_youth/features/housing/domain/notice.dart';
import 'package:everything_about_youth/features/housing/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';
import '../support/pump_app.dart';

Finder get _body => find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;

FakeHousingRepository _repo() => FakeHousingRepository(
  pages: [
    NoticePage.fromJson(pageJson(items: [summaryJson()])),
  ],
  detail: NoticeDetail.fromJson(detailJson()),
);

void main() {
  testWidgets('소득 대비: 월 소득이 없으면 열 대신 입력 안내를 보여 준다', (tester) async {
    await pumpApp(tester, _repo(), location: '/housing/notices/n1');
    await tester.scrollUntilVisible(find.text('16A'), 300, scrollable: _body);
    expect(find.text('내 월 소득 대비'), findsNothing);
    expect(find.textContaining('월 소득을 넣으면'), findsOneWidget);
  });

  testWidgets('소득 대비: 월 소득을 넣으면 주택형마다 임대료 비율과 보증금 개월 수가 보인다', (tester) async {
    final container = await pumpApp(tester, _repo(), location: '/housing/notices/n1');
    await container.read(profileProvider.notifier).save(const ApplicantProfile(monthlyIncomeMan: 300));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('16A'), 300, scrollable: _body);
    expect(find.text('내 월 소득 대비'), findsOneWidget);
    expect(find.text('임대료 8% · 보증금 17개월치'), findsOneWidget);
    expect(find.textContaining('300만원 기준'), findsOneWidget);
    expect(find.textContaining('월 소득을 넣으면'), findsNothing);
  });
}
