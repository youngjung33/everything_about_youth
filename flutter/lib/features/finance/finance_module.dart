import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/bootstrap/bootstrap_task.dart';
import '../../core/feature/feature_module.dart';
import '../../core/feature/profile_home.dart';
import '../../core/feature/saved_home.dart';
import '../../core/feature/week_deadline.dart';
import '../../core/recent/recent_home.dart';
import 'presentation/bootstrap_tasks.dart';
import 'presentation/finance_profile_home.dart';
import 'presentation/finance_recent_home.dart';
import 'presentation/finance_saved_home.dart';
import 'presentation/finance_week_deadlines.dart';
import 'presentation/finance_routes.dart';
import 'presentation/pages/scheme_detail_page.dart';
import 'presentation/pages/scheme_list_page.dart';
import 'presentation/pages/profile_page.dart';
import 'presentation/pages/scheme_schedule_page.dart';
import 'presentation/pages/saved_schemes_page.dart';

/// 청년 주거·자금 서비스가 코어에 꽂히는 **앱 어댑터**. 라우트·홈 카드·시작 작업만 담당한다.
/// use case·저장소 조립은 [FinanceContainer], UI 상태는 `presentation/providers.dart`.
class FinanceModule extends FeatureModule {
  const FinanceModule({List<BootstrapTask>? bootstrapTasks}) : _bootstrapTasks = bootstrapTasks;

  final List<BootstrapTask>? _bootstrapTasks; // 테스트·주입용 시작 작업 목록. null 이면 기본값

  @override
  String get id => 'finance';

  @override
  String get basePath => FinanceRoutes.base;

  @override
  bool get defaultEnabled => true;

  @override
  FeatureEntry get entry => const FeatureEntry(
    title: '청년 주거·자금',
    description: '전세·보증금·청약저축 등 주거 자금 제도를 모아 보고, 내 조건으로 신청 가능 여부를 확인합니다.',
    icon: Icons.account_balance_outlined,
  );

  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: FinanceRoutes.base,
      builder: (context, state) => const SchemeListPage(),
      routes: [
        GoRoute(path: 'profile', builder: (context, state) => const ProfilePage()),
        GoRoute(path: 'saved', builder: (context, state) => const SavedSchemesPage()),
        GoRoute(path: 'schedule', builder: (context, state) => const SchemeSchedulePage()),
        GoRoute(
          path: 'schemes/:id',
          builder: (context, state) => SchemeDetailPage(id: state.pathParameters['id']!),
        ),
      ],
    ),
  ];

  @override
  List<BootstrapTask> get bootstrapTasks => _bootstrapTasks ?? financeBootstrapTasks;

  @override
  WeekDeadlineSnapshot loadWeekDeadlines(WidgetRef ref) =>
      watchFinanceWeekDeadlines(ref, section: entry.title);

  @override
  SavedHomeSnapshot loadSaved(WidgetRef ref) => watchFinanceSaved(ref, section: entry.title);

  @override
  ProfileHomeSnapshot loadProfileStatus(WidgetRef ref) => watchFinanceProfile(ref, section: entry.title);

  @override
  RecentHomeSnapshot loadRecent(WidgetRef ref) => watchFinanceRecent(ref, section: entry.title);
}
