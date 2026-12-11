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
import 'presentation/living_profile_home.dart';
import 'presentation/living_recent_home.dart';
import 'presentation/living_saved_home.dart';
import 'presentation/living_week_deadlines.dart';
import 'presentation/living_routes.dart';
import 'presentation/pages/guide_detail_page.dart';
import 'presentation/pages/guide_list_page.dart';
import 'presentation/pages/guide_schedule_page.dart';
import 'presentation/pages/profile_page.dart';
import 'presentation/pages/saved_guides_page.dart';

/// 이사·생활 서비스가 코어에 꽂히는 **앱 어댑터**. 라우트·홈 카드·시작 작업만 담당한다.
/// use case·저장소 조립은 [LivingContainer], UI 상태는 `presentation/providers.dart`.
class LivingModule extends FeatureModule {
  const LivingModule({List<BootstrapTask>? bootstrapTasks}) : _bootstrapTasks = bootstrapTasks;

  final List<BootstrapTask>? _bootstrapTasks; // 테스트·주입용 시작 작업 목록. null 이면 기본값

  @override
  String get id => 'living';

  @override
  String get basePath => LivingRoutes.base;

  @override
  bool get defaultEnabled => true;

  @override
  FeatureEntry get entry => const FeatureEntry(
    title: '이사·생활',
    description: '전입·임대차·공과금 등 이사·생활 절차 안내를 모아 봅니다.',
    icon: Icons.home_work_outlined,
  );

  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: LivingRoutes.base,
      builder: (context, state) => const GuideListPage(),
      routes: [
        GoRoute(path: 'saved', builder: (context, state) => const SavedGuidesPage()),
        GoRoute(path: 'schedule', builder: (context, state) => const GuideSchedulePage()),
        GoRoute(path: 'profile', builder: (context, state) => const ProfilePage()),
        GoRoute(
          path: 'guides/:id',
          builder: (context, state) => GuideDetailPage(id: state.pathParameters['id']!),
        ),
      ],
    ),
  ];

  @override
  List<BootstrapTask> get bootstrapTasks => _bootstrapTasks ?? livingBootstrapTasks;

  @override
  WeekDeadlineSnapshot loadWeekDeadlines(WidgetRef ref) =>
      watchLivingWeekDeadlines(ref, section: entry.title);

  @override
  SavedHomeSnapshot loadSaved(WidgetRef ref) => watchLivingSaved(ref, section: entry.title);

  @override
  ProfileHomeSnapshot loadProfileStatus(WidgetRef ref) => watchLivingProfile(ref, section: entry.title);

  @override
  RecentHomeSnapshot loadRecent(WidgetRef ref) => watchLivingRecent(ref, section: entry.title);
}
