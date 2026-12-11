import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feature/profile_home.dart';
import 'benefits_routes.dart';
import 'providers.dart';

/// 청년 혜택 내 조건 비어 있음을 홈 스냅샷으로 읽는다.
ProfileHomeSnapshot watchBenefitsProfile(WidgetRef ref, {required String section}) {
  final profile = ref.watch(profileProvider);
  return ProfileHomeSnapshot(
    active: true,
    empty: profile.isEmpty,
    section: section,
    route: profile.isEmpty ? BenefitsRoutes.profile : null,
  );
}