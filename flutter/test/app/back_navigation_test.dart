import 'package:everything_about_youth/app/shell/account_menu.dart';
import 'package:everything_about_youth/core/auth/auth_mode.dart';
import 'package:everything_about_youth/core/legal/legal_paths.dart';
import 'package:everything_about_youth/features/home/home_page.dart';
import 'package:everything_about_youth/features/housing/domain/notice.dart';
import 'package:everything_about_youth/features/legal/privacy_policy_page.dart';
import 'package:everything_about_youth/features/login/login_page.dart';
import 'package:everything_about_youth/features/update_required/update_required_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_app_update.dart';
import '../support/fake_auth_server.dart';
import '../support/fixtures.dart';
import '../support/pump_app.dart';

NoticePage _page() => NoticePage.fromJson(pageJson(items: [summaryJson()]));

void main() {
  final repo = FakeHousingRepository(pages: [_page()]);

  Future<void> systemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  group('뒤로 가기', () {
    testWidgets('홈에서는 시스템 뒤로 가기가 화면을 바꾸지 않는다', (tester) async {
      await pumpApp(tester, repo);
      expect(find.byType(HomePage), findsOneWidget);

      final handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(handled, isFalse);
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('강제 로그인 화면에서는 시스템 뒤로 가기가 앱 종료를 맡긴다', (tester) async {
      await pumpApp(tester, repo, authMode: AuthMode.none);
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);

      final handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(handled, isFalse);
      expect(find.byType(LoginPage), findsOneWidget);
    });

    testWidgets('강제 업데이트 화면에서는 시스템 뒤로 가기로 나가지 않는다', (tester) async {
      await pumpApp(tester, repo, update: FakeAppUpdateRemote.required());
      expect(find.byType(UpdateRequiredPage), findsOneWidget);

      final handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(handled, isTrue);
      expect(find.byType(UpdateRequiredPage), findsOneWidget);
    });

    testWidgets('서랍이 열려 있으면 시스템 뒤로 가기는 서랍만 닫는다', (tester) async {
      await pumpApp(tester, repo, size: const Size(400, 800));
      await tester.tap(find.byTooltip('메뉴'));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationDrawer), findsOneWidget);

      await systemBack(tester);

      expect(find.byType(NavigationDrawer), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('푸터에서 연 약관은 < 와 시스템 뒤로 가기가 둘 다 보던 화면으로 돌아온다', (tester) async {
      await pumpApp(tester, repo);
      await tester.tap(find.text('개인정보 처리방침'));
      await tester.pumpAndSettle();
      expect(find.byType(PrivacyPolicyPage), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(PrivacyPolicyPage), findsNothing);

      await tester.tap(find.text('개인정보 처리방침'));
      await tester.pumpAndSettle();
      await systemBack(tester);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(PrivacyPolicyPage), findsNothing);
    });

    testWidgets('주소로만 연 약관에서 뒤로 가면 홈으로 간다', (tester) async {
      await pumpApp(tester, repo, location: LegalPaths.privacy);
      expect(find.byType(PrivacyPolicyPage), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(PrivacyPolicyPage), findsNothing);
    });

    testWidgets('섹션 첫 화면의 < 와 시스템 뒤로 가기는 둘 다 홈으로 간다', (tester) async {
      await pumpApp(tester, repo);
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      expect(find.text('접수 일정'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('접수 일정'), findsNothing);

      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      await systemBack(tester);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('접수 일정'), findsNothing);
    });

    testWidgets('서비스 안에서 연 화면은 한 칸씩 닫히고, 첫 화면에서 한 번 더 누르면 홈이다', (tester) async {
      await pumpApp(tester, repo);
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('내 조건'));
      await tester.pumpAndSettle();
      expect(find.text('만 나이'), findsOneWidget);

      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
      expect(find.text('접수 일정'), findsOneWidget);
      expect(find.text('만 나이'), findsNothing);

      await systemBack(tester);
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('주소로 연 내 조건에서 저장하면 그 서비스 목록으로 돌아온다', (tester) async {
      await pumpApp(tester, repo, location: '/housing/profile', size: const Size(1200, 2400));
      expect(find.text('저장'), findsOneWidget);

      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();

      expect(find.text('접수 일정'), findsOneWidget);
      expect(find.text('만 나이'), findsNothing);
    });

    testWidgets('헤더에서 연 로그인은 < 와 시스템 뒤로 가기가 둘 다 보던 화면으로 돌아온다', (tester) async {
      await pumpApp(tester, repo, authMode: AuthMode.guest, authServer: FakeAuthServer());
      await tester.tap(find.byKey(AccountMenu.loginKey));
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);

      await tester.tap(find.byKey(AccountMenu.loginKey));
      await tester.pumpAndSettle();
      await systemBack(tester);

      expect(find.byType(LoginPage), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
    });
  });
}
