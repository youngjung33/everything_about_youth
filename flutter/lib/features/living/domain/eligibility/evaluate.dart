import '../applicant_profile.dart';
import '../living_guide.dart';

/// living 참고 판정 결과
class LivingEligibilityResult {
  const LivingEligibilityResult({required this.verdict, required this.reasons, required this.notes});

  final String verdict; // eligible | check | ineligible
  final List<String> reasons; // 판정 사유
  final List<String> notes; // 추가 안내
}

const _youthMin = 19;
const _youthMax = 39;

const livingUnjudgedNote = '이번 판정에 넣지 않은 기준: 필요 서류, 관할 기관 절차. 기관 안내가 우선합니다.';

class _LivingRule {
  const _LivingRule({this.minAge, this.maxAge, this.requiresYouth, this.requiresResidenceMatch, this.alwaysCheck});
  final int? minAge;
  final int? maxAge;
  final bool? requiresYouth;
  final bool? requiresResidenceMatch;
  final String? alwaysCheck;
}

const _rules = <String, _LivingRule>{
  'move_in': _LivingRule(requiresResidenceMatch: true, alwaysCheck: '전입신고는 관할 주민센터·정부24 절차와 필요 서류를 기관 안내에서 확인하세요.'),
  'lease': _LivingRule(minAge: 19, maxAge: null, requiresYouth: false, requiresResidenceMatch: true, alwaysCheck: '확정일자·임대차 계약 순서와 등기부등본 확인이 중요합니다.'),
  'moving': _LivingRule(requiresResidenceMatch: true, alwaysCheck: '이사 당일 실측·하자 기록, 열쇠·관리비·주차 등을 계약서와 맞춰 확인하세요.'),
  'utilities': _LivingRule(requiresResidenceMatch: true, alwaysCheck: '전기·가스·수도·인터넷 명의 변경·해지 절차는 사업자마다 다릅니다.'),
  'registry': _LivingRule(requiresResidenceMatch: true, alwaysCheck: '등기·주민센터 업무는 관할 기관 안내를 따르세요.'),
  'waste': _LivingRule(requiresResidenceMatch: true, alwaysCheck: '쓰레기 배출·재활용 규정은 지자체·관리사무소 기준을 확인하세요.'),
  'other': _LivingRule(alwaysCheck: '절차 유형을 특정할 수 없어 기관 공식 안내 확인이 필요합니다.'),
};

/// 생활 안내와 신청자 조건으로 참고 판정한다.
LivingEligibilityResult evaluateLivingEligibility({
  required String procedureTypeId,
  required List<Region> regions,
  required ApplicantProfile profile,
}) {
  final rule = _rules[procedureTypeId] ?? _rules['other']!;
  final notes = <String>[if (rule.alwaysCheck != null) rule.alwaysCheck!, livingUnjudgedNote];
  final fails = <String>[];
  final unknowns = <String>[];

  if (procedureTypeId == 'other') {
    return LivingEligibilityResult(verdict: 'check', reasons: const ['절차 유형을 알 수 없어 안내를 특정할 수 없습니다.'], notes: notes);
  }
  if (profile.isEmpty) {
    return LivingEligibilityResult(verdict: 'check', reasons: const ["'내 조건'을 입력하면 참고 판정을 제공합니다."], notes: notes);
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
      fails.add('연령 기준 미충족 (대상: $range)');
    }
  }
  if (rule.requiresResidenceMatch == true && regions.isNotEmpty) {
    if (profile.residenceSido == null) {
      unknowns.add('거주 시도 입력 필요 (지역 안내가 있는 절차)');
    } else if (!regions.any((r) => r.sido == profile.residenceSido)) {
      fails.add('거주 지역이 안내 대상 지역과 다릅니다');
    }
  }
  if (fails.isNotEmpty) return LivingEligibilityResult(verdict: 'ineligible', reasons: fails, notes: notes);
  if (unknowns.isNotEmpty) return LivingEligibilityResult(verdict: 'check', reasons: unknowns, notes: notes);
  return LivingEligibilityResult(verdict: 'eligible', reasons: const ['입력하신 조건으로 절차 안내를 계속 볼 수 있습니다.'], notes: notes);
}

/// 판정 한글 라벨
String livingVerdictLabel(String verdict) => switch (verdict) {
  'eligible' => '신청 가능',
  'ineligible' => '신청 불가',
  _ => '조건 확인 필요',
};
