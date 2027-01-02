import '../applicant_profile.dart';
import '../job_posting.dart';

/// 일자리 참고 판정 결과
class JobsEligibilityResult {
  const JobsEligibilityResult({required this.verdict, required this.reasons, required this.notes});

  final String verdict; // eligible | check | ineligible
  final List<String> reasons; // 판정 사유
  final List<String> notes; // 추가 안내
}

const _youthMin = 19;
const _youthMax = 39;
const jobsUnjudgedNote = '이번 판정에 넣지 않은 기준: 학력, 경력, 가점, 전형 일정. 공고문이 우선합니다.';

/// 일자리 자격 규칙
class _JobsRule {
  const _JobsRule({this.minAge, this.maxAge, this.softMinAge, this.softMaxAge, this.softOutside = false, this.softAgeReason, this.requiresYouth, this.requiresResidenceMatch, this.needsReview, this.alwaysCheck});
  final int? minAge; // 최소 나이
  final int? maxAge; // 최대 나이
  final int? softMinAge; // 확인 필요로 보는 하한
  final int? softMaxAge; // 확인 필요로 보는 상한
  final bool softOutside; // 범위 밖이면 항상 확인 필요
  final String? softAgeReason; // 경계 연령 안내
  final bool? requiresYouth; // 청년 필수 여부
  final bool? requiresResidenceMatch; // 거주 지역 일치 필요 여부
  final String? needsReview; // 항상 확인이 필요한 사유
  final String? alwaysCheck; // 항상 확인할 안내
}

const _noAgeLimit = '공통 연령 제한이 없어 지원 자격은 공고별로 확인이 필요합니다';
const _edgeAge = '공고마다 연령 기준과 병역 기간 연장이 다름';
const _youthNote = '청년 전용 채용은 연령·거주지·학력 요건이 공고마다 다릅니다.';
const _internNote = '인턴·체험은 기간·시간·지원금·재학·졸업 요건이 다릅니다.';

const _rules = <String, _JobsRule>{
  'public_official': _JobsRule(minAge: 18, alwaysCheck: '공무원 시험은 직급·가산점·응시자격(학력·연령)을 매 공고별로 확인해야 합니다.'),
  'public_corp': _JobsRule(needsReview: _noAgeLimit, alwaysCheck: '공기업 채용은 NCS·학력·가점·전형 일정을 기관 공고에서 확인하세요.'),
  'youth': _JobsRule(minAge: _youthMin, maxAge: _youthMax, softMinAge: 15, softMaxAge: 49, softAgeReason: _edgeAge, alwaysCheck: _youthNote),
  'new_grad': _JobsRule(needsReview: _noAgeLimit, alwaysCheck: '신입 채용은 졸업 시기·경력 제한(신입 지원 가능 여부)을 공고 본문에서 확인하세요.'),
  'intern': _JobsRule(minAge: 15, maxAge: 34, softOutside: true, softAgeReason: '인턴 연령 제한 여부는 공고마다 다름', alwaysCheck: _internNote),
  'other': _JobsRule(requiresResidenceMatch: false, requiresYouth: false, alwaysCheck: '채용 유형을 특정할 수 없어 기관 공식 공고 확인이 필요합니다.'),
};

// 서버 CURATED_HIRE_RULES 와 같은 curated slug 키.
const _curatedRules = <String, _JobsRule>{
  'work24-job-list': _JobsRule(needsReview: _noAgeLimit, alwaysCheck: '고용24 채용정보는 민간·공공 공고를 모은 검색 서비스입니다.'),
  'work24-youth': _JobsRule(minAge: _youthMin, maxAge: 34, softMinAge: 15, softMaxAge: _youthMax, softAgeReason: _edgeAge, needsReview: '참여 요건은 프로그램·공고별로 확인이 필요합니다', alwaysCheck: _youthNote),
  'youth-intern-portal': _JobsRule(minAge: _youthMin, maxAge: 34, softMinAge: 15, softMaxAge: _youthMax, softAgeReason: _edgeAge, needsReview: '재학·졸업 여부와 모집 기간은 프로그램별로 확인이 필요합니다', alwaysCheck: _internNote),
  'local-youth-employ': _JobsRule(minAge: _youthMin, maxAge: 34, softMinAge: 15, softMaxAge: 49, softAgeReason: _edgeAge, needsReview: '거주지 요건과 모집 기간은 지자체 공고에서 확인이 필요합니다', alwaysCheck: _youthNote),
};

String _status({String? start, String? end, required String today}) {
  if (start != null && start.isNotEmpty && today.compareTo(start) < 0) return 'upcoming';
  if (end != null && end.isNotEmpty && today.compareTo(end) > 0) return 'closed';
  return 'open';
}

/// 채용 공고와 신청자 조건으로 참고 판정한다.
JobsEligibilityResult evaluateJobsEligibility({
  required String hireTypeId,
  String? curatedSlug,
  String? applicationStart,
  String? applicationEnd,
  required List<Region> regions,
  required ApplicantProfile profile,
  required String today,
}) {
  final override = _curatedRules[curatedSlug];
  final rule = override ?? _rules[hireTypeId] ?? _rules['other']!;
  final notes = <String>[if (rule.alwaysCheck != null) rule.alwaysCheck!, jobsUnjudgedNote];
  final fails = <String>[];
  final unknowns = <String>[];

  if (_status(start: applicationStart, end: applicationEnd, today: today) == 'closed') {
    return JobsEligibilityResult(verdict: 'ineligible', reasons: const ['신청이 마감되었습니다.'], notes: notes);
  }
  if (override == null && hireTypeId == 'other') {
    return JobsEligibilityResult(verdict: 'check', reasons: const ['채용 유형을 알 수 없어 자격을 판정할 수 없습니다.'], notes: notes);
  }
  if (profile.isEmpty) {
    return JobsEligibilityResult(verdict: 'check', reasons: const ["'내 조건'을 입력하면 신청 가능 여부를 판정합니다."], notes: notes);
  }
  if (rule.requiresYouth == true) {
    if (profile.age == null) {
      unknowns.add('나이 입력 필요 (청년: 만 $_youthMin~$_youthMax세)');
    } else if (profile.age! < _youthMin || profile.age! > _youthMax) {
      fails.add('청년 연령 기준 미충족 (만 $_youthMin~$_youthMax세)');
    }
  }
  if (rule.minAge != null || rule.maxAge != null) {
    final range = '만 ${rule.minAge ?? 0}세${rule.maxAge != null ? ' ~ ${rule.maxAge}세' : ' 이상'}';
    if (profile.age == null) {
      unknowns.add('나이 입력 필요 (대상: $range)');
    } else if ((rule.minAge != null && profile.age! < rule.minAge!) || (rule.maxAge != null && profile.age! > rule.maxAge!)) {
      final age = profile.age!;
      final soft = rule.softOutside ||
          (rule.softMinAge != null && rule.minAge != null && age < rule.minAge! && age >= rule.softMinAge!) ||
          (rule.softMaxAge != null && rule.maxAge != null && age > rule.maxAge! && age <= rule.softMaxAge!);
      if (soft) {
        unknowns.add("연령 예외 확인 필요 (대상: $range, ${rule.softAgeReason ?? '예외 기준 있음'})");
      } else {
        fails.add('연령 기준 미충족 (대상: $range)');
      }
    }
  }
  if (rule.requiresResidenceMatch == true && regions.isNotEmpty) {
    if (profile.residenceSido == null) {
      unknowns.add('거주 시도 입력 필요 (지역 한정 채용)');
    } else if (!regions.any((r) => r.sido == profile.residenceSido)) {
      fails.add('거주 지역이 공고 대상 지역과 다릅니다');
    }
  }
  if (rule.needsReview != null) unknowns.add(rule.needsReview!);
  if (fails.isNotEmpty) return JobsEligibilityResult(verdict: 'ineligible', reasons: fails, notes: notes);
  if (unknowns.isNotEmpty) return JobsEligibilityResult(verdict: 'check', reasons: unknowns, notes: notes);
  return JobsEligibilityResult(verdict: 'eligible', reasons: const ['입력하신 조건이 이 공고의 일반 기준을 충족합니다.'], notes: notes);
}

/// 판정 한글 라벨
String jobsVerdictLabel(String verdict) => switch (verdict) {
  'eligible' => '신청 가능',
  'ineligible' => '신청 불가',
  _ => '조건 확인 필요',
};
