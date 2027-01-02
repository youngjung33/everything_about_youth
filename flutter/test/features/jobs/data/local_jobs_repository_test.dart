import 'package:everything_about_youth/features/jobs/data/local/local_jobs_repository.dart';
import 'package:everything_about_youth/features/jobs/domain/applicant_profile.dart';
import 'package:everything_about_youth/features/jobs/domain/failures.dart';
import 'package:everything_about_youth/features/jobs/domain/jobs_filters.dart';
import 'package:everything_about_youth/features/jobs/domain/repositories/saved_posting_local_store.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemorySaved implements SavedPostingLocalStore {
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
  test('공무원 채용 주소가 종료된 고시 사이트이면 실패한다', () async {
    final repo = LocalJobsRepository(saved: _MemorySaved());
    final page = await repo.searchPostings(filters: JobsFilters.initial, profile: ApplicantProfile.empty);
    final gosi = page.items.firstWhere((item) => item.id == 'local_jobs_gosi-go');
    expect(gosi.url, 'https://gongmuwon.gosi.kr/intro.do');
    final kwater = page.items.firstWhere((item) => item.id == 'local_jobs_kwater-hire');
    expect(kwater.url, 'https://kwater.recruit-zone.co.kr/');
  });

  test('채용 허브가 깨진 공식 주소를 가리키면 실패한다', () async {
    final repo = LocalJobsRepository(saved: _MemorySaved());
    final page = await repo.searchPostings(filters: JobsFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.firstWhere((item) => item.id == 'local_jobs_kwater-hire').url, 'https://kwater.recruit-zone.co.kr/');
    expect(page.items.firstWhere((item) => item.id == 'local_jobs_alio-public').url, 'https://job.alio.go.kr/recruit.do');
    expect(
      page.items.firstWhere((item) => item.id == 'local_jobs_nps-hire').url,
      'https://www.nps.or.kr/pnsgdnc/hiregdnc/getOHAE0004M0List.do',
    );
    expect(
      page.items.firstWhere((item) => item.id == 'local_jobs_work24-job-list').url,
      'https://www.work24.go.kr/wk/a/b/1200/retriveDtlEmpSrchList.do',
    );
  });

  test('없는 공고는 실패한다', () async {
    final repo = LocalJobsRepository(saved: _MemorySaved());
    await expectLater(repo.getPosting('missing', profile: ApplicantProfile.empty), throwsA(isA<JobPostingNotFound>()));
  });

  test('고용24 채용정보는 연령 상한이 없는 항목별 규칙을 쓴다', () async {
    final repo = LocalJobsRepository(saved: _MemorySaved());
    final detail = await repo.getPosting('local_jobs_work24-job-list', profile: const ApplicantProfile(age: 50));
    expect(detail.summary.hireTypeId, 'other');
    expect(detail.summary.eligibility?.reasons.single, contains('공통 연령 제한이 없어'));
  });

  test('공기업 채용은 나이 없이 신청 가능이 되지 않는다', () async {
    final repo = LocalJobsRepository(saved: _MemorySaved());
    final detail = await repo.getPosting(
      'local_jobs_alio-public',
      profile: const ApplicantProfile(isHomeless: true),
    );
    expect(detail.summary.eligibility?.verdict.name, isNot('eligible'));
  });

  test('고용24 API 공고는 네트워크 없이 기관 주소만 보여 준다', () async {
    final repo = LocalJobsRepository(saved: _MemorySaved());
    final page = await repo.searchPostings(filters: JobsFilters.initial, profile: ApplicantProfile.empty);
    expect(page.items.any((item) => item.id == 'local_jobs_work24_api_portal' && item.url == 'https://www.work24.go.kr'), isTrue);
    expect(page.items.any((item) => item.id == 'local_jobs_alio-public'), isTrue);
  });
}
