import 'package:everything_about_youth/core/navigation/app_back.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('decideAppBack', () {
    test('닫을 페이지가 없고 종료 경로면 앱을 떠난다', () {
      expect(
        decideAppBack(
          drawerOpen: false,
          rootCanPop: false,
          branchCanPop: false,
          inShell: true,
          atExitPath: true,
          locked: false,
        ),
        AppBackAction.leaveApp,
      );
    });

    test('셸 밖에서는 브랜치를 닫을 수 있어도 브랜치를 건드리지 않는다', () {
      expect(
        decideAppBack(
          drawerOpen: false,
          rootCanPop: false,
          branchCanPop: true,
          inShell: false,
          atExitPath: false,
          locked: false,
        ),
        AppBackAction.goHome,
      );
    });

    test('강제 업데이트 경로는 화면을 유지한다', () {
      expect(
        decideAppBack(
          drawerOpen: false,
          rootCanPop: false,
          branchCanPop: false,
          inShell: false,
          atExitPath: false,
          locked: true,
        ),
        AppBackAction.stay,
      );
    });

    test('잠금이어도 루트 스택이 있으면 먼저 닫는다', () {
      expect(
        decideAppBack(
          drawerOpen: false,
          rootCanPop: true,
          branchCanPop: false,
          inShell: false,
          atExitPath: false,
          locked: true,
        ),
        AppBackAction.popRoot,
      );
    });

    test('서랍이 열려 있으면 아래 페이지를 닫지 않는다', () {
      expect(
        decideAppBack(
          drawerOpen: true,
          rootCanPop: true,
          branchCanPop: true,
          inShell: true,
          atExitPath: false,
          locked: false,
        ),
        AppBackAction.closeDrawer,
      );
    });

    test('루트에 화면이 있으면 서비스 페이지보다 먼저 닫는다', () {
      expect(
        decideAppBack(
          drawerOpen: false,
          rootCanPop: true,
          branchCanPop: true,
          inShell: true,
          atExitPath: false,
          locked: false,
        ),
        AppBackAction.popRoot,
      );
    });

    test('섹션 첫 화면은 홈으로 간다', () {
      expect(
        decideAppBack(
          drawerOpen: false,
          rootCanPop: false,
          branchCanPop: false,
          inShell: true,
          atExitPath: false,
          locked: false,
        ),
        AppBackAction.goHome,
      );
    });

    test('성공 시 서비스 스택의 페이지만 닫는다', () {
      expect(
        decideAppBack(
          drawerOpen: false,
          rootCanPop: false,
          branchCanPop: true,
          inShell: true,
          atExitPath: false,
          locked: false,
        ),
        AppBackAction.popBranch,
      );
    });
  });

  group('isAppBackExitPath / isAppBackLockedPath', () {
    test('알 수 없는 경로는 종료·잠금이 아니다', () {
      expect(isAppBackExitPath('/housing'), isFalse);
      expect(isAppBackExitPath('/legal/privacy'), isFalse);
      expect(isAppBackLockedPath('/'), isFalse);
      expect(isAppBackLockedPath('/login'), isFalse);
    });

    test('성공 시 홈·로그인·스플래시는 종료 경로다', () {
      expect(isAppBackExitPath('/'), isTrue);
      expect(isAppBackExitPath('/login'), isTrue);
      expect(isAppBackExitPath('/splash'), isTrue);
    });

    test('성공 시 강제 업데이트는 잠금 경로다', () {
      expect(isAppBackLockedPath('/update-required'), isTrue);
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
