import 'package:everything_about_youth/features/living/data/local/living_local_catalog.dart';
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
  test('잘못된 정부24 민원코드가 로컬 안내에 남아 있으면 실패한다', () async {
    final repo = LocalLivingRepository(saved: _MemorySaved());
    final page = await repo.searchGuides(filters: LivingFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.any((item) => item.url?.contains('PTR00005033') ?? false), isFalse);
    final moveIn = page.items.firstWhere((item) => item.id == 'local_living_move-in-report');
    expect(moveIn.url, contains('CappBizCD=13100000016'));
  });

  test('잘못된 절차 안내가 남으면 실패한다', () {
    final text = [
      for (final e in livingLocalCatalog) ...[e.title, e.summary, for (final s in e.steps) '${s.title} ${s.summary}'],
    ].join(' ');
    for (final wrong in ['임대인과 협의', '전출 후 14일', '등기·택배 별도', '임대인 동의(필요 시)']) {
      expect(text, isNot(contains(wrong)));
    }
    expect(text, contains('별도의 전출신고가 없습니다'));
  });

  test('없는 안내는 실패한다', () async {
    final repo = LocalLivingRepository(saved: _MemorySaved());
    await expectLater(repo.getGuide('missing', profile: ApplicantProfile.empty), throwsA(isA<LivingGuideNotFound>()));
  });

  test('주소가 없어도 curated 안내는 기관 페이지 확인으로 떨어지지 않는다', () async {
    final repo = LocalLivingRepository(saved: _MemorySaved());
    final page = await repo.searchGuides(
      filters: LivingFilters.initial,
      profile: const ApplicantProfile(age: 29, residenceSido: '서울'),
    );
    final item = page.items.firstWhere((e) => e.id == 'local_living_utilities-transfer');
    expect(item.url, isNull);
    expect(item.eligibility?.reasons, isNot(contains('기관 페이지에서 확인')));
  });

  test('서울 종량제 안내는 다른 시도 거주이면 신청 불가다', () async {
    final repo = LocalLivingRepository(saved: _MemorySaved());
    final detail = await repo.getGuide(
      'local_living_seoul-waste-guide',
      profile: const ApplicantProfile(residenceSido: '부산'),
    );
    expect(detail.summary.eligibility?.verdict.name, 'ineligible');
  });

  test('주소가 없는 curated 안내도 목록에 남긴다', () async {
    final repo = LocalLivingRepository(saved: _MemorySaved());
    final page = await repo.searchGuides(filters: LivingFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.any((item) => item.id == 'local_living_utilities-transfer' && item.url == null), isTrue);
    expect(page.items.any((item) => item.id == 'local_living_move-in-report' && item.url != null), isTrue);
  });
}
