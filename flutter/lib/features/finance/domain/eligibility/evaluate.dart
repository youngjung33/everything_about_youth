import '../applicant_profile.dart';
import '../finance_scheme.dart';

/// 금융 참고 판정 결과
class FinanceEligibilityResult {
  const FinanceEligibilityResult({required this.verdict, required this.reasons, required this.notes});

  final String verdict; // eligible | check | ineligible
  final List<String> reasons; // 판정 사유
  final List<String> notes; // 추가 안내
}

const _youthMin = 19;
const _youthMax = 39;
const _standardsYear = 2026;
const _urban = [3813363, 5866270, 8168429, 8802202, 9326985, 9906263, 10485541, 11064819];

const financeUnjudgedNote = '이번 판정에 넣지 않은 기준: LTV·DSR, 신용·기존 대출, 청약 가입기간·납입횟수. 기관 안내가 우선합니다.';

class _FinanceRule {
  const _FinanceRule({this.minAge, this.maxAge, this.requiresYouth, this.requiresHomeless, this.requiresResidenceMatch, this.incomePercent, this.alwaysCheck});
  final int? minAge;
  final int? maxAge;
  final bool? requiresYouth;
  final bool? requiresHomeless;
  final bool? requiresResidenceMatch;
  final int? incomePercent;
  final String? alwaysCheck;
}

const _rules = <String, _FinanceRule>{
  'jeonse_loan': _FinanceRule(minAge: _youthMin, maxAge: _youthMax, requiresYouth: true, requiresHomeless: true, incomePercent: 100, alwaysCheck: '전세·주택자금 대출은 LTV·DSR·보유주택·연소득 기준이 금융사·상품마다 다릅니다.'),
  'lease_deposit': _FinanceRule(minAge: _youthMin, maxAge: _youthMax, requiresYouth: true, requiresHomeless: true, incomePercent: 100, alwaysCheck: '임대보증금 대출·지원은 임차보증금·소득·무주택 요건을 기관 공식 안내에서 확인하세요.'),
  'housing_savings': _FinanceRule(minAge: 19, maxAge: 39, requiresYouth: true, alwaysCheck: '청약·주택저축은 가입 기간·순위·무주택 요건이 다릅니다.'),
  'guarantee': _FinanceRule(minAge: _youthMin, maxAge: _youthMax, requiresYouth: true, alwaysCheck: '보증·보증보험은 보증한도·신용·채무 조건이 있습니다.'),
  'tax_benefit': _FinanceRule(requiresYouth: false, incomePercent: 120, alwaysCheck: '세금·소득공제는 소득·주택 보유·공제 한도가 다릅니다.'),
  'other': _FinanceRule(requiresResidenceMatch: false, alwaysCheck: '제도 유형을 특정할 수 없어 기관 공식 안내 확인이 필요합니다.'),
};

int _incomeLimit(int percent, int size) {
  final clamped = size.clamp(1, 8);
  final bonus = clamped == 1 ? 20 : clamped == 2 ? 10 : 0;
  return ((_urban[clamped - 1] * (percent + bonus)) / 100).round();
}

String _won(int value) {
  final digits = value.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return '$buf원';
}

({List<String> fails, List<String> unknowns}) _checkIncome(int percent, ApplicantProfile profile) {
  final fails = <String>[];
  final unknowns = <String>[];
  final size = profile.householdSize;
  final income = profile.monthlyIncomeMan == null ? null : profile.monthlyIncomeMan! * 10000;
  if (size != null && income != null) {
    final limit = _incomeLimit(percent, size);
    if (income > limit) {
      fails.add('소득 기준 초과 (도시근로자 $size인 가구 월 ${_won(limit)} 이하, 입력 ${_won(income)})');
    }
    return (fails: fails, unknowns: unknowns);
  }
  if (profile.incomeRatioPercent != null) {
    if (profile.incomeRatioPercent! > percent) fails.add('소득 기준 초과 (기준: 도시근로자 $percent% 이하)');
    return (fails: fails, unknowns: unknowns);
  }
  if (size == null) unknowns.add('가구원수 입력 필요 (기준: 도시근로자 $percent% 이하)');
  if (income == null) unknowns.add('월 소득 입력 필요 (기준: 도시근로자 $percent% 이하)');
  return (fails: fails, unknowns: unknowns);
}

String _status({String? start, String? end, required String today}) {
  if (start != null && start.isNotEmpty && today.compareTo(start) < 0) return 'upcoming';
  if (end != null && end.isNotEmpty && today.compareTo(end) > 0) return 'closed';
  return 'open';
}

/// 금융 제도와 신청자 조건으로 참고 판정한다.
FinanceEligibilityResult evaluateFinanceEligibility({
  required String productTypeId,
  String? applicationStart,
  String? applicationEnd,
  required List<Region> regions,
  required ApplicantProfile profile,
  required String today,
}) {
  final rule = _rules[productTypeId] ?? _rules['other']!;
  final notes = <String>[
    if (rule.alwaysCheck != null) rule.alwaysCheck!,
    financeUnjudgedNote,
    if (rule.incomePercent != null) '$_standardsYear년 도시근로자 소득 기준표로 판정했습니다. 세부 조건은 기관 공식 안내가 우선합니다.',
  ];
  final fails = <String>[];
  final unknowns = <String>[];

  if (_status(start: applicationStart, end: applicationEnd, today: today) == 'closed') {
    return FinanceEligibilityResult(verdict: 'ineligible', reasons: const ['신청이 마감되었습니다.'], notes: notes);
  }
  if (productTypeId == 'other') {
    return FinanceEligibilityResult(verdict: 'check', reasons: const ['정책 분류를 알 수 없어 자격을 판정할 수 없습니다.'], notes: notes);
  }
  if (profile.isEmpty) {
    return FinanceEligibilityResult(verdict: 'check', reasons: const ["'내 조건'을 입력하면 신청 가능 여부를 판정합니다."], notes: notes);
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
  if (rule.requiresHomeless == true && profile.isHomeless == false) fails.add('무주택 요건을 충족하지 않습니다');
  if (rule.requiresHomeless == true && profile.isHomeless == null) unknowns.add('무주택 여부 입력 필요');
  if (rule.requiresResidenceMatch == true && regions.isNotEmpty) {
    if (profile.residenceSido == null) {
      unknowns.add('거주 시도 입력 필요 (지역 한정 정책)');
    } else if (!regions.any((r) => r.sido == profile.residenceSido)) {
      fails.add('거주 지역이 정책 대상 지역과 다릅니다');
    }
  }
  if (rule.incomePercent != null) {
    final income = _checkIncome(rule.incomePercent!, profile);
    fails.addAll(income.fails);
    unknowns.addAll(income.unknowns);
  }
  if (fails.isNotEmpty) return FinanceEligibilityResult(verdict: 'ineligible', reasons: fails, notes: notes);
  if (unknowns.isNotEmpty) return FinanceEligibilityResult(verdict: 'check', reasons: unknowns, notes: notes);
  return FinanceEligibilityResult(verdict: 'eligible', reasons: const ['입력하신 조건이 일반 청년 정책 기준을 충족합니다.'], notes: notes);
}

/// 판정 한글 라벨
String financeVerdictLabel(String verdict) => switch (verdict) {
  'eligible' => '신청 가능',
  'ineligible' => '신청 불가',
  _ => '조건 확인 필요',
};
