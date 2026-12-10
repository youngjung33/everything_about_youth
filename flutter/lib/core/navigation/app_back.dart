import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// 시스템 뒤로 가기, 상단바 `<`, 제스처가 같이 쓰는 결정.
enum AppBackAction {
  /// 열린 서랍만 닫는다.
  closeDrawer,

  /// 셸 위에 쌓인 화면(로그인, 약관, 바텀시트)을 닫는다.
  popRoot,

  /// 지금 서비스 자식 라우터의 화면을 하나 닫는다.
  popBranch,

  /// 홈으로 간다. 섹션 첫 화면, 안내, 약관처럼 더 닫을 화면이 없을 때.
  goHome,

  /// 홈·강제 로그인·스플래시. 앱이 시스템에게 종료를 맡긴다.
  leaveApp,

  /// 강제 업데이트처럼 뒤로 가기로 나가면 안 된다. 화면을 유지한다.
  stay,
}

/// 조건 저장처럼 "이 화면만 닫고, 스택이 없으면 지정한 곳으로" 갈 때의 결정.
enum AppPopChoice {
  /// 지금 내비게이터에서 한 칸 닫는다.
  pop,

  /// 닫을 스택이 없어 지정한 경로로 간다.
  fallback,

  /// 닫을 스택도 대체 경로도 없다. 그대로 둔다.
  stay,
}

/// 뒤로 가기 한 번의 결과를 고른다. 위젯에 의존하지 않는다.
///
/// 순서: 서랍 → 셸 위 화면 → (셸 안이면) 서비스 스택 → 잠금이면 유지 →
/// 종료 허용 경로면 종료 → 아니면 홈.
///
/// [inShell] 이 false 이면 [branchCanPop] 은 무시한다. 셸 밖에서 홈 브랜치 스택을
/// 잘못 닫지 않기 위함이다.
AppBackAction decideAppBack({
  required bool drawerOpen, // 서랍이 열려 있는지
  required bool rootCanPop, // 루트 내비게이터에 셸 위 화면이 있는지
  required bool branchCanPop, // 지금 서비스 스택을 닫을 수 있는지
  required bool inShell, // AppShell(서비스 자식 라우터) 안인지
  required bool atExitPath, // 홈·로그인·스플래시처럼 종료를 시스템에 맡길 경로
  required bool locked, // 강제 업데이트처럼 뒤로로 나가면 안 되는 경로
}) {
  if (drawerOpen) return AppBackAction.closeDrawer;
  if (rootCanPop) return AppBackAction.popRoot;
  if (inShell && branchCanPop) return AppBackAction.popBranch;
  if (locked) return AppBackAction.stay;
  if (atExitPath) return AppBackAction.leaveApp;
  return AppBackAction.goHome;
}

/// 화면을 닫을 수 없으면 [hasFallback] 일 때만 대체 경로로 간다.
AppPopChoice decidePop({required bool canPop, required bool hasFallback}) {
  if (canPop) return AppPopChoice.pop;
  if (hasFallback) return AppPopChoice.fallback;
  return AppPopChoice.stay;
}

/// 메뉴 경로가 몇 번째 자식 라우터인지. 0 은 홈. 모르는 경로는 홈.
int shellBranchIndex(String path, List<String> sectionPaths) {
  for (var i = 0; i < sectionPaths.length; i++) {
    final base = sectionPaths[i];
    if (base.isEmpty) continue;
    if (path == base || path.startsWith('$base/')) return i + 1;
  }
  return 0;
}

/// 홈·강제 로그인·스플래시처럼 시스템 종료로 넘길 경로인지.
///
/// 문자열은 `app/paths.dart` 의 loginPath·splashPath 와 같아야 한다. core 가 app 을
/// import 하지 않으려고 여기에 둔다.
bool isAppBackExitPath(String path) => path == '/' || path == '/login' || path == '/splash';

/// 강제 업데이트처럼 뒤로 가기를 삼켜야 하는 경로인지.
///
/// 문자열은 `app/paths.dart` 의 updateRequiredPath 와 같아야 한다.
bool isAppBackLockedPath(String path) => path == '/update-required';

/// 라우터가 만든 내비게이터 키. 셸 밖(로그인·약관)에서도 같은 뒤로 가기를 쓰려고 둔다.
class AppBackBindings {
  static GlobalKey<NavigatorState>? rootNavigator; // 셸 위 화면(로그인·약관·시트)
  static List<GlobalKey<NavigatorState>> branchNavigators = const []; // 홈 + 서비스 자식 라우터
  static List<String> sectionPaths = const []; // 서비스 basePath. 가지 순서와 같다

  /// [buildRouter] 가 라우터를 만들 때 한 번 연결한다.
  static void install({
    required GlobalKey<NavigatorState> root,
    required List<GlobalKey<NavigatorState>> branches,
    required List<String> sections,
  }) {
    rootNavigator = root;
    branchNavigators = branches;
    sectionPaths = sections;
  }
}

/// 셸 안의 화면이 자식 라우터로 섹션을 바꾸게 해 주는 범위.
class AppBackScope extends InheritedWidget {
  const AppBackScope({super.key, required this.shell, required super.child});

  final StatefulNavigationShell shell; // 서비스별 자식 라우터

  static AppBackScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppBackScope>();
  }

  @override
  bool updateShouldNotify(AppBackScope oldWidget) => oldWidget.shell.currentIndex != shell.currentIndex;
}

/// 안드로이드 시스템 뒤로(버튼·제스처)를 [AppBack.handle] 로 보낸다. 웹은 브라우저 히스토리를 쓴다.
///
/// 셸 안·밖 화면이 같은 규칙을 쓰도록 [AppShell]·로그인·약관·스플래시·강제 업데이트에 둔다.
/// Scaffold(서랍) 아래에 두어야 열린 서랍을 먼저 닫을 수 있다.
class AppBackAbsorb extends StatelessWidget {
  const AppBackAbsorb({super.key, required this.child});

  final Widget child; // 감쌀 화면

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return child;
    return BackButtonListener(onBackButtonPressed: () => AppBack.handle(context), child: child);
  }
}

/// 뒤로 가기와 섹션 이동. 상단바, 시스템 뒤로 가기, 메뉴, 조건 저장이 이 클래스만 부른다.
abstract final class AppBack {
  /// 서랍·스택·홈·종료·잠금을 한 규칙으로 처리한다. 처리했으면 true. 종료는 false.
  static Future<bool> handle(BuildContext context) async {
    final scaffold = Scaffold.maybeOf(context);
    final shell = AppBackScope.maybeOf(context)?.shell;
    final inShell = shell != null;
    final index = shell?.currentIndex ?? 0;
    final branches = AppBackBindings.branchNavigators;
    final branch = inShell && index >= 0 && index < branches.length ? branches[index].currentState : null;
    final root = AppBackBindings.rootNavigator?.currentState;
    final path = GoRouterState.of(context).uri.path;
    final action = decideAppBack(
      drawerOpen: scaffold?.isDrawerOpen ?? false,
      rootCanPop: root?.canPop() ?? false,
      branchCanPop: branch?.canPop() ?? false,
      inShell: inShell,
      atExitPath: isAppBackExitPath(path),
      locked: isAppBackLockedPath(path),
    );
    switch (action) {
      case AppBackAction.closeDrawer:
        scaffold!.closeDrawer();
        return true;
      case AppBackAction.popRoot:
        root!.pop();
        return true;
      case AppBackAction.popBranch:
        branch!.pop();
        return true;
      case AppBackAction.goHome:
        GoRouter.of(context).go('/');
        return true;
      case AppBackAction.leaveApp:
        return false;
      case AppBackAction.stay:
        return true;
    }
  }

  /// 섹션 첫 화면은 그 자식 라우터로 연다. 그 아래 경로(상세·일정)는 그 주소로 연다.
  ///
  /// [reset] 이면 그 섹션에 남아 있던 스택을 버리고 첫 화면으로 간다.
  /// 같은 섹션을 다시 누르거나 홈으로 갈 때도 첫 화면으로 맞춘다.
  static void open(BuildContext context, String path, {bool reset = false}) {
    final shell = AppBackScope.maybeOf(context)?.shell;
    if (shell == null) {
      GoRouter.of(context).go(path);
      return;
    }
    final sections = AppBackBindings.sectionPaths;
    final index = shellBranchIndex(path, sections);
    final base = index == 0 ? '/' : sections[index - 1];
    if (path != base) {
      GoRouter.of(context).go(path);
      return;
    }
    shell.goBranch(index, initialLocation: reset || index == 0 || shell.currentIndex == index);
  }

  /// 이 화면을 닫는다. 스택이 없으면 [fallback] (서비스 첫 화면)으로 가고, 그것도 없으면 그대로 둔다.
  static void pop(BuildContext context, {String? fallback}) {
    final choice = decidePop(canPop: Navigator.of(context).canPop(), hasFallback: fallback != null && fallback.isNotEmpty);
    switch (choice) {
      case AppPopChoice.pop:
        Navigator.of(context).pop();
      case AppPopChoice.fallback:
        GoRouter.of(context).go(fallback!);
      case AppPopChoice.stay:
        break;
    }
  }
}

/// 페이지 상단바의 `<`. 시스템 뒤로 가기와 같은 [AppBack.handle] 을 부른다.
class AppBackLeading extends StatelessWidget {
  const AppBackLeading({super.key});

  @override
  Widget build(BuildContext context) {
    return BackButton(onPressed: () => AppBack.handle(context));
  }
}
