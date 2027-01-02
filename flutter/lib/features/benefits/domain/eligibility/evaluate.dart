import '../applicant_profile.dart';

/// 혜택 참고 판정 결과
class BenefitsEligibilityResult {
  const BenefitsEligibilityResult({required this.verdict, required this.reasons, required this.notes});

  final String verdict; // eligible | check | ineligible
  final List<String> reasons; // 판정 사유
  final List<String> notes; // 추가 안내
}

const benefitsUnjudgedNote = '이번 판정에 넣지 않은 기준: 학력·재학, 가구 유형, 사업자·업력, 필요 서류. 기관 안내가 우선합니다.';

/// curated 정책 자격 규칙
class _BenefitsRule {
  const _BenefitsRule({required this.minAge, required this.maxAge, this.softMaxAge, this.softAgeReason, this.requiresHomeless = false, required this.needsReview, required this.alwaysCheck});
  final int minAge; // 최소 나이
  final int maxAge; // 최대 나이
  final int? softMaxAge; // 확인 필요로 보는 상한
  final String? softAgeReason; // 경계 연령 안내
  final bool requiresHomeless; // 무주택 필수 여부
  final String needsReview; // 항상 확인이 필요한 사유
  final String alwaysCheck; // 항상 확인할 안내
}

// 서버 CURATED_PROGRAM_RULES 와 같은 curated slug 키.
const _curatedRules = <String, _BenefitsRule>{
  'national-employment-support': _BenefitsRule(minAge: 15, maxAge: 69, needsReview: '취업 상태·소득·재산에 따른 참여 유형은 고용24나 고용센터에서 확인이 필요합니다', alwaysCheck: '15~34세 청년은 청년첫취업지원으로 참여할 수 있습니다(병역 기간 가산 최대 37세).'),
  'youth-rent-support': _BenefitsRule(minAge: 18, maxAge: 34, softMaxAge: 37, softAgeReason: '군 복무 기간만큼 최대 37세까지 연장 가능', requiresHomeless: true, needsReview: '소득·재산 기준과 모집 기간은 해당 연도 공고에서 확인이 필요합니다', alwaysCheck: '부모와 따로 사는 무주택 청년이 대상입니다.'),
  'youth-tomorrow-savings': _BenefitsRule(minAge: 15, maxAge: 39, needsReview: '근로·사업소득, 가구 소득인정액, 모집 기간은 해당 연도 공고에서 확인이 필요합니다', alwaysCheck: '기준 중위소득 50% 이하 가구의 일하는 청년이 대상입니다.'),
};

/// curated 정책과 신청자 조건으로 참고 판정한다.
BenefitsEligibilityResult evaluateCuratedBenefit(String slug, ApplicantProfile profile) {
  final rule = _curatedRules[slug];
  if (rule == null) {
    return const BenefitsEligibilityResult(verdict: 'check', reasons: ['정책 분류를 알 수 없어 자격을 판정할 수 없습니다.'], notes: [benefitsUnjudgedNote]);
  }
  final notes = [rule.alwaysCheck, benefitsUnjudgedNote];
  if (profile.isEmpty) {
    return BenefitsEligibilityResult(verdict: 'check', reasons: const ["'내 조건'을 입력하면 신청 가능 여부를 판정합니다."], notes: notes);
  }
  final fails = <String>[];
  final unknowns = <String>[];
  final range = '만 ${rule.minAge}세 ~ ${rule.maxAge}세';
  final age = profile.age;
  if (age == null) {
    unknowns.add('나이 입력 필요 (대상: $range)');
  } else if (rule.softMaxAge != null && age > rule.maxAge && age <= rule.softMaxAge!) {
    unknowns.add("연령 예외 확인 필요 (대상: $range, ${rule.softAgeReason ?? '예외 기준 있음'})");
  } else if (age < rule.minAge || age > rule.maxAge) {
    fails.add('연령 기준 미충족 (대상: $range)');
  }
  if (rule.requiresHomeless && profile.isHomeless == false) fails.add('무주택 요건을 충족하지 않습니다');
  if (rule.requiresHomeless && profile.isHomeless == null) unknowns.add('무주택 여부 입력 필요');
  unknowns.add(rule.needsReview);
  if (fails.isNotEmpty) return BenefitsEligibilityResult(verdict: 'ineligible', reasons: fails, notes: notes);
  return BenefitsEligibilityResult(verdict: 'check', reasons: unknowns, notes: notes);
}
