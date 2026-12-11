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
import 'presentation/housing_profile_home.dart';
import 'presentation/housing_recent_home.dart';
import 'presentation/housing_saved_home.dart';
import 'presentation/housing_week_deadlines.dart';
import 'presentation/housing_routes.dart';
import 'presentation/pages/notice_detail_page.dart';
import 'presentation/pages/notice_list_page.dart';
import 'presentation/pages/profile_page.dart';
import 'presentation/pages/notice_schedule_page.dart';
import 'presentation/pages/saved_notices_page.dart';

/// 임대주택 서비스가 코어에 꽂히는 **앱 어댑터**. 라우트·홈 카드·시작 작업만 담당한다.
/// use case·저장소 조립은 [HousingContainer], UI 상태는 `presentation/providers.dart`.
class HousingModule extends FeatureModule {
  /// [bootstrapTasks] 를 넘기면 기본 시작 작업 대신 그것을 쓴다. (테스트에서 서버 호출을 막을 때)
  const HousingModule({List<BootstrapTask>? bootstrapTasks}) : _bootstrapTasks = bootstrapTasks;

  final List<BootstrapTask>? _bootstrapTasks; // 테스트·주입용 시작 작업 목록. null 이면 기본값

  @override
  String get id => 'housing';

  @override
  String get basePath => HousingRoutes.base;

  @override
  FeatureEntry get entry => const FeatureEntry(
    title: '임대주택',
    description: 'LH·SH·iH·GH·마이홈·청약홈의 공고를 모아 보고, 내 조건으로 신청 가능 여부를 확인합니다.',
    icon: Icons.apartment_outlined,
  );

  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: HousingRoutes.base,
      builder: (context, state) => const NoticeListPage(),
      routes: [
        GoRoute(path: 'profile', builder: (context, state) => const ProfilePage()),
        GoRoute(path: 'saved', builder: (context, state) => const SavedNoticesPage()),
        GoRoute(path: 'schedule', builder: (context, state) => const NoticeSchedulePage()),
        GoRoute(
          path: 'notices/:id',
          builder: (context, state) => NoticeDetailPage(id: state.pathParameters['id']!),
        ),
      ],
    ),
  ];

  @override
  List<BootstrapTask> get bootstrapTasks => _bootstrapTasks ?? housingBootstrapTasks;

  @override
  WeekDeadlineSnapshot loadWeekDeadlines(WidgetRef ref) =>
      watchHousingWeekDeadlines(ref, section: entry.title);

  @override
  SavedHomeSnapshot loadSaved(WidgetRef ref) => watchHousingSaved(ref, section: entry.title);

  @override
  ProfileHomeSnapshot loadProfileStatus(WidgetRef ref) => watchHousingProfile(ref, section: entry.title);

  @override
  RecentHomeSnapshot loadRecent(WidgetRef ref) => watchHousingRecent(ref, section: entry.title);
}
