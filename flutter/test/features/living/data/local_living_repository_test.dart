import 'package:everything_about_youth/features/living/data/local/local_living_repository.dart';
import 'package:everything_about_youth/features/living/domain/applicant_profile.dart';
import 'package:everything_about_youth/features/living/domain/failures.dart';
import 'package:everything_about_youth/features/living/domain/living_filters.dart';
import 'package:everything_about_youth/features/living/domain/repositories/saved_guide_local_store.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemorySaved implements SavedGuideLocalStore {
  List<String> _ids = [];
  @override
  List<String> get current => _ids;
  @override
  bool get isLoaded => true;
  @override
  Future<List<String>> load() async => _ids;
  @override
  Future<void> replace(List<String> ids) async => _ids = [...ids];
}

void main() {
  test('없는 안내는 실패한다', () async {
    final repo = LocalLivingRepository(saved: _MemorySaved());
    await expectLater(repo.getGuide('missing', profile: ApplicantProfile.empty), throwsA(isA<LivingGuideNotFound>()));
  });

  test('주소가 없는 curated 안내도 목록에 남긴다', () async {
    final repo = LocalLivingRepository(saved: _MemorySaved());
    final page = await repo.searchGuides(filters: LivingFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.any((item) => item.id == 'local_living_utilities-transfer' && item.url == null), isTrue);
    expect(page.items.any((item) => item.id == 'local_living_move-in-report' && item.url != null), isTrue);
  });
}
