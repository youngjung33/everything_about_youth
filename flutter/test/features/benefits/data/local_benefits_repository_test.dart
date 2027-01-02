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
    expect(page.items.map((e) => e.id), ['local_benefits_youth-rent-support']);
  });

  test('범위를 넘은 페이지는 비어 있다', () async {
    final repo = LocalBenefitsRepository(saved: _MemorySaved());
    final page = await repo.searchPrograms(filters: BenefitFilters.initial, profile: ApplicantProfile.empty, page: 9);
    expect(page.items, isEmpty);
  });

  test('연령 상한을 넘은 대표 정책은 신청 불가다', () async {
    final repo = LocalBenefitsRepository(saved: _MemorySaved());
    final detail = await repo.getProgram('local_benefits_youth-tomorrow-savings', profile: const ApplicantProfile(age: 45));
    expect(detail.summary.eligibility?.verdict.name, 'ineligible');
  });

  test('온통청년은 네트워크 없이 대표 정책과 기관 주소를 보여 준다', () async {
    final repo = LocalBenefitsRepository(saved: _MemorySaved());
    final page = await repo.searchPrograms(filters: BenefitFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items, hasLength(4));
    expect(page.items.last.url, 'https://www.youthcenter.go.kr');
  });

  test('대표 정책을 저장하면 관심 목록에 남는다', () async {
    final repo = LocalBenefitsRepository(saved: _MemorySaved());
    await repo.saveProgram('local_benefits_youth-rent-support');
    final saved = await repo.fetchSaved(profile: ApplicantProfile.empty);
    expect(saved.items.single.title, '청년월세 지원');
  });
}
