import 'package:everything_about_youth/features/benefits/data/local/local_benefits_repository.dart';
import 'package:everything_about_youth/features/benefits/domain/applicant_profile.dart';
import 'package:everything_about_youth/features/benefits/domain/benefit_filters.dart';
import 'package:everything_about_youth/features/benefits/domain/failures.dart';
import 'package:everything_about_youth/features/benefits/domain/repositories/saved_program_local_store.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemorySaved implements SavedProgramLocalStore {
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
  test('없는 정책은 실패한다', () async {
    final repo = LocalBenefitsRepository(saved: _MemorySaved());
    await expectLater(repo.getProgram('missing', profile: ApplicantProfile.empty), throwsA(isA<BenefitsProgramNotFound>()));
  });

  test('분류가 기타인 온통 주소는 주거 분류 필터에서 빠진다', () async {
    final repo = LocalBenefitsRepository(saved: _MemorySaved());
    final page = await repo.searchPrograms(
      filters: BenefitFilters.initial.copyWith(categoryIds: {'housing'}),
      profile: ApplicantProfile.empty,
    );
    expect(page.items, isEmpty);
  });

  test('온통청년은 네트워크 없이 기관 주소만 보여 준다', () async {
    final repo = LocalBenefitsRepository(saved: _MemorySaved());
    final page = await repo.searchPrograms(filters: BenefitFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items, hasLength(1));
    expect(page.items.single.url, 'https://www.youthcenter.go.kr');
  });
}
