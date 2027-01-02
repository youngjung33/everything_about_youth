import 'package:everything_about_youth/features/finance/data/local/local_finance_repository.dart';
import 'package:everything_about_youth/features/finance/domain/applicant_profile.dart';
import 'package:everything_about_youth/features/finance/domain/failures.dart';
import 'package:everything_about_youth/features/finance/domain/finance_filters.dart';
import 'package:everything_about_youth/features/finance/domain/repositories/saved_scheme_local_store.dart';
import 'package:everything_about_youth/features/finance/domain/scheme_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemorySaved implements SavedSchemeLocalStore {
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
  test('청약 안내가 한국주택금융공사 청약 경로이면 실패한다', () async {
    final repo = LocalFinanceRepository(saved: _MemorySaved());
    final page = await repo.searchSchemes(filters: FinanceFilters.initial, profile: ApplicantProfile.empty);
    final savings = page.items.firstWhere((item) => item.id == 'local_finance_cheongyak-savings');
    expect(savings.url, isNot(contains('hf.go.kr/ko/sub02')));
    expect(savings.organization, '청약홈');
    final youthJeonse = page.items.firstWhere((item) => item.id == 'local_finance_hf-youth-jeonse');
    expect(youthJeonse.url, isNot(contains('hf.go.kr/ko/sub02')));
    expect(youthJeonse.organization, '주택도시기금');
  });

  test('주택금융 보증 안내가 옛 홈페이지로 가면 실패한다', () async {
    final repo = LocalFinanceRepository(saved: _MemorySaved());
    final page = await repo.searchSchemes(filters: FinanceFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.firstWhere((item) => item.id == 'local_finance_hf-guarantee').url, 'https://bank.hf.go.kr/');
  });

  test('없는 제도는 실패한다', () async {
    final repo = LocalFinanceRepository(saved: _MemorySaved());
    await expectLater(repo.getScheme('missing', profile: ApplicantProfile.empty), throwsA(isA<FinanceSchemeNotFound>()));
  });

  test('상시가 아닌 제도는 상시 문구와 상시 건수에서 빠진다', () async {
    final repo = LocalFinanceRepository(saved: _MemorySaved());
    final page = await repo.searchSchemes(filters: FinanceFilters.initial, profile: ApplicantProfile.empty);
    for (final id in ['local_finance_local-jeonse-support', 'local_finance_income-tax-deduction']) {
      final item = page.items.firstWhere((e) => e.id == id);
      expect(item.summary, isNot(contains('상시 신청')));
      expect(standingSchemeCount(today: page.today, notices: [item]), 0);
    }
  });

  test('소득공제 소득 상한을 넘으면 신청 불가다', () async {
    final repo = LocalFinanceRepository(saved: _MemorySaved());
    final detail = await repo.getScheme(
      'local_finance_income-tax-deduction',
      profile: const ApplicantProfile(isHomeless: true, monthlyIncomeMan: 700),
    );
    expect(detail.summary.eligibility?.verdict.name, 'ineligible');
  });

  test('전세대출은 무주택만으로 신청 가능이 되지 않는다', () async {
    final repo = LocalFinanceRepository(saved: _MemorySaved());
    final detail = await repo.getScheme(
      'local_finance_hf-youth-jeonse',
      profile: const ApplicantProfile(isHomeless: true),
    );
    expect(detail.summary.eligibility?.verdict.name, isNot('eligible'));
  });

  test('온통 금융은 네트워크 없이 기관 주소만 보여 준다', () async {
    final repo = LocalFinanceRepository(saved: _MemorySaved());
    final page = await repo.searchSchemes(filters: FinanceFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.any((item) => item.id == 'local_finance_ontong_portal' && item.url == 'https://www.youthcenter.go.kr'), isTrue);
    expect(page.items.any((item) => item.id == 'local_finance_hf-youth-jeonse'), isTrue);
  });
}
