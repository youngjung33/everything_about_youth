import 'package:everything_about_youth/core/navigation/app_back.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('decideAppBack', () {
    test('닫을 페이지가 없고 홈이면 앱을 떠난다', () {
      expect(
        decideAppBack(drawerOpen: false, rootCanPop: false, branchCanPop: false, path: '/'),
        AppBackAction.leaveApp,
      );
    });

    test('알 수 없는 경로는 홈으로 보낸다', () {
      expect(
        decideAppBack(drawerOpen: false, rootCanPop: false, branchCanPop: false, path: '/nope'),
        AppBackAction.goHome,
      );
    });

    test('빈 경로는 앱을 종료하지 않는다', () {
      expect(
        decideAppBack(drawerOpen: false, rootCanPop: false, branchCanPop: false, path: ''),
        AppBackAction.goHome,
      );
    });

    test('서랍이 열려 있으면 아래 페이지를 닫지 않는다', () {
      expect(
        decideAppBack(drawerOpen: true, rootCanPop: true, branchCanPop: true, path: '/housing/notices/1'),
        AppBackAction.closeDrawer,
      );
    });

    test('루트에 화면이 있으면 서비스 페이지보다 먼저 닫는다', () {
      expect(
        decideAppBack(drawerOpen: false, rootCanPop: true, branchCanPop: true, path: '/housing'),
        AppBackAction.popRoot,
      );
    });

    test('섹션 첫 화면은 홈으로 간다', () {
      expect(
        decideAppBack(drawerOpen: false, rootCanPop: false, branchCanPop: false, path: '/housing'),
        AppBackAction.goHome,
      );
    });

    test('성공 시 서비스 스택의 페이지만 닫는다', () {
      expect(
        decideAppBack(drawerOpen: false, rootCanPop: false, branchCanPop: true, path: '/housing/profile'),
        AppBackAction.popBranch,
      );
    });
  });

  group('shellBranchIndex', () {
    const sections = ['/housing', '/jobs'];

    test('빈 경로와 없는 경로는 홈 분기다', () {
      expect(shellBranchIndex('', sections), 0);
      expect(shellBranchIndex('/legal/privacy', sections), 0);
      expect(shellBranchIndex('/unavailable/housing', sections), 0);
    });

    test('이름이 겹치는 경로는 그 섹션이 아니다', () {
      expect(shellBranchIndex('/housingx', sections), 0);
      expect(shellBranchIndex('/jobs-old', sections), 0);
    });

    test('성공 시 하위 경로도 그 섹션 분기다', () {
      expect(shellBranchIndex('/housing', sections), 1);
      expect(shellBranchIndex('/housing/notices/n1', sections), 1);
      expect(shellBranchIndex('/jobs/saved', sections), 2);
    });
  });

  group('decidePop', () {
    test('닫을 수 없고 fallback 이 없으면 머문다', () {
      expect(decidePop(canPop: false, hasFallback: false), AppPopChoice.stay);
    });

    test('닫을 수 없으면 fallback 으로 간다', () {
      expect(decidePop(canPop: false, hasFallback: true), AppPopChoice.fallback);
    });

    test('성공 시 페이지를 닫고 fallback 은 쓰지 않는다', () {
      expect(decidePop(canPop: true, hasFallback: true), AppPopChoice.pop);
    });
  });
}
