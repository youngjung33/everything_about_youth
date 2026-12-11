import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/bootstrap/bootstrap_task.dart';
import '../../core/feature/feature_module.dart';
import '../../core/feature/profile_home.dart';
import '../../core/feature/saved_home.dart';
import '../../core/feature/week_deadline.dart';
import '../../core/recent/recent_home.dart';
import 'presentation/benefits_profile_home.dart';
import 'presentation/benefits_recent_home.dart';
import 'presentation/benefits_saved_home.dart';
import 'presentation/benefits_week_deadlines.dart';
import 'presentation/bootstrap_tasks.dart';
import 'presentation/benefits_routes.dart';
import 'presentation/pages/program_detail_page.dart';
import 'presentation/pages/program_list_page.dart';
import 'presentation/pages/profile_page.dart';
import 'presentation/pages/program_schedule_page.dart';
import 'presentation/pages/saved_programs_page.dart';

/// 청년 혜택 서비스가 코어에 꽂히는 **앱 어댑터**. 라우트·홈 카드·시작 작업만 담당한다.
/// use case·저장소 조립은 [BenefitsContainer], UI 상태는 `presentation/providers.dart`.
class BenefitsModule extends FeatureModule {
  const BenefitsModule({List<BootstrapTask>? bootstrapTasks}) : _bootstrapTasks = bootstrapTasks;

  final List<BootstrapTask>? _bootstrapTasks; // 테스트·주입용 시작 작업 목록. null 이면 기본값

  @override
  String get id => 'benefits';

  @override
  String get basePath => BenefitsRoutes.base;

  @override
  FeatureEntry get entry => const FeatureEntry(
    title: '청년 혜택',
    description: '주거·일자리·금융 등 청년 정책을 모아 보고, 내 조건으로 신청 가능 여부를 확인합니다.',
    icon: Icons.volunteer_activism_outlined,
  );

  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: BenefitsRoutes.base,
      builder: (context, state) => const ProgramListPage(),
      routes: [
        GoRoute(path: 'profile', builder: (context, state) => const ProfilePage()),
        GoRoute(path: 'saved', builder: (context, state) => const SavedProgramsPage()),
        GoRoute(path: 'schedule', builder: (context, state) => const ProgramSchedulePage()),
        GoRoute(
          path: 'programs/:id',
          builder: (context, state) => ProgramDetailPage(id: state.pathParameters['id']!),
        ),
      ],
    ),
  ];

  @override
  List<BootstrapTask> get bootstrapTasks => _bootstrapTasks ?? benefitsBootstrapTasks;

  @override
  WeekDeadlineSnapshot loadWeekDeadlines(WidgetRef ref) =>
      watchBenefitsWeekDeadlines(ref, section: entry.title);

  @override
  SavedHomeSnapshot loadSaved(WidgetRef ref) => watchBenefitsSaved(ref, section: entry.title);

  @override
  ProfileHomeSnapshot loadProfileStatus(WidgetRef ref) => watchBenefitsProfile(ref, section: entry.title);

  @override
  RecentHomeSnapshot loadRecent(WidgetRef ref) => watchBenefitsRecent(ref, section: entry.title);
}
