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

/// 연소득 상한(원). 월 소득 × 12 로 비교한다.
class _AnnualIncome {
  const _AnnualIncome(this.limitWon, {this.exceptionLimitWon, this.exceptionReason, this.newlywedLimitWon, this.personal = false, this.requiresIncome = false});
  final int limitWon; // 기본 상한
  final int? exceptionLimitWon; // 예외 상한. 이 구간은 확인 필요
  final String? exceptionReason; // 예외 상한 안내
  final int? newlywedLimitWon; // 신혼가구 상한
  final bool personal; // 본인 소득 기준 여부
  final bool requiresIncome; // 소득 증빙 필요 여부
}

/// 금융 자격 규칙
class _FinanceRule {
  const _FinanceRule({this.minAge, this.maxAge, this.softMinAge, this.softMaxAge, this.softAgeReason, this.requiresYouth, this.requiresHomeless, this.requiresResidenceMatch, this.incomePercent, this.annualIncome, this.needsReview, this.eligibleReason, this.alwaysCheck});
  final int? minAge; // 최소 나이
  final int? maxAge; // 최대 나이
  final int? softMinAge; // 확인 필요로 보는 하한
  final int? softMaxAge; // 확인 필요로 보는 상한
  final String? softAgeReason; // 경계 연령 안내
  final bool? requiresYouth; // 청년 필수 여부
  final bool? requiresHomeless; // 무주택 필수 여부
  final bool? requiresResidenceMatch; // 거주 지역 일치 필요 여부
  final int? incomePercent; // 소득 비율(%)
  final _AnnualIncome? annualIncome; // 연소득 상한
  final String? needsReview; // 항상 확인이 필요한 사유
  final String? eligibleReason; // 충족 시 사유
  final String? alwaysCheck; // 항상 확인할 안내
}

const _productEligible = '입력하신 조건이 이 상품의 기본 기준을 충족합니다.';
const _butimokIncome = _AnnualIncome(50000000, exceptionLimitWon: 60000000, exceptionReason: '2자녀 이상·혁신도시 이전 공공기관 종사자 등은 6,000만원까지 가능', newlywedLimitWon: 75000000);
const _butimokNote = '부부합산 연소득 5,000만원 이하(신혼가구 7,500만원), 순자산 3.74억원 이하(2027년) 무주택 세대주가 대상입니다.';

// 서버 CURATED_PRODUCT_RULES 와 같은 curated slug 키.
const _curatedRules = <String, _FinanceRule>{
  'hf-youth-jeonse': _FinanceRule(minAge: 19, maxAge: 34, softMaxAge: 39, softAgeReason: '중소·중견기업 재직자 등은 병역 기간만큼 최대 만 39세까지 연장 가능', requiresHomeless: true, annualIncome: _butimokIncome, eligibleReason: _productEligible, alwaysCheck: _butimokNote),
  'butimok-loan': _FinanceRule(minAge: 19, requiresHomeless: true, annualIncome: _butimokIncome, eligibleReason: _productEligible, alwaysCheck: _butimokNote),
  'youth-cheongyak': _FinanceRule(minAge: 19, maxAge: 34, softMaxAge: 40, softAgeReason: '병역 이행 기간(최대 6년)을 빼고 계산한 나이가 만 34세 이하면 가입 가능', requiresHomeless: true, annualIncome: _AnnualIncome(70000000, personal: true, requiresIncome: true), eligibleReason: _productEligible, alwaysCheck: '직전 과세기간 연소득 7,000만원 이하인 무주택자가 대상입니다. 비과세 혜택은 별도 요건이 있습니다.'),
  'cheongyak-savings': _FinanceRule(eligibleReason: '나이·소득·주택 소유와 관계없이 가입할 수 있습니다(1인 1계좌).', alwaysCheck: '청약 순위는 가입 기간·납입 횟수·무주택 여부에 따라 달라집니다.'),
  'hug-deposit-loan': _FinanceRule(needsReview: '나이·소득 공통 제한은 없으며, 보증금·주택 가격·계약 기간 등 상품별 요건 확인이 필요합니다', alwaysCheck: 'HUG 보증 가입 가능 여부와 보증료는 상품별 안내에서 확인하세요.'),
  'hf-guarantee': _FinanceRule(needsReview: '나이·소득 공통 제한은 없으며, 상품별 보증 한도·신용·채무 조건 확인이 필요합니다', alwaysCheck: 'HF 보증 조건은 상품마다 다릅니다.'),
  'income-tax-deduction': _FinanceRule(requiresHomeless: true, annualIncome: _AnnualIncome(70000000, requiresIncome: true), eligibleReason: _productEligible, alwaysCheck: '총급여 7,000만원 이하인 무주택 세대주(또는 그 배우자) 근로자가 대상입니다. 다음 해 2월 말까지 은행에 무주택확인서를 내야 합니다.'),
  'local-jeonse-support': _FinanceRule(minAge: 19, maxAge: 34, softMinAge: 18, softMaxAge: 49, softAgeReason: '지자체마다 청년 연령 기준이 다름', requiresHomeless: true, needsReview: '소득 기준과 모집 기간은 거주지 지자체 공고에서 확인이 필요합니다', alwaysCheck: '지자체 전·월세 지원은 거주지·연령·소득 요건이 공고마다 다릅니다.'),
};

({List<String> fails, List<String> unknowns}) _checkAnnualIncome(_AnnualIncome rule, ApplicantProfile profile) {
  final fails = <String>[];
  final unknowns = <String>[];
  final newlywedLimit = rule.newlywedLimitWon;
  final limit = newlywedLimit != null && profile.isNewlywed == true ? newlywedLimit : rule.limitWon;
  final monthly = profile.monthlyIncomeMan;
  if (monthly == null) {
    unknowns.add('월 소득 입력 필요 (기준: 연 ${_won(limit)} 이하)');
    return (fails: fails, unknowns: unknowns);
  }
  final annual = monthly * 10000 * 12;
  if (rule.requiresIncome && annual <= 0) {
    unknowns.add('소득 요건 확인 필요 (소득이 있어야 대상이 되며, 세부 요건은 기관 안내 확인)');
    return (fails: fails, unknowns: unknowns);
  }
  if (annual <= limit) return (fails: fails, unknowns: unknowns);
  final detail = '기준: 연 ${_won(limit)} 이하, 입력 환산 연 ${_won(annual)}';
  if (rule.exceptionLimitWon != null && annual <= rule.exceptionLimitWon!) {
    unknowns.add('소득 예외 대상 확인 필요 ($detail, ${rule.exceptionReason ?? '예외 기준 있음'})');
  } else if (newlywedLimit != null && annual <= newlywedLimit && profile.isNewlywed == null && profile.isMarried != false) {
    unknowns.add('신혼부부 여부 입력 필요 (신혼가구는 연 ${_won(newlywedLimit)} 이하)');
  } else if (rule.personal && (profile.householdSize ?? 1) > 1) {
    unknowns.add('본인 소득 확인 필요 ($detail, 가구 합산이 아닌 본인 소득 기준)');
  } else {
    fails.add('소득 기준 초과 ($detail)');
  }
  return (fails: fails, unknowns: unknowns);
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
  String? curatedSlug,
  String? applicationStart,
  String? applicationEnd,
  required List<Region> regions,
  required ApplicantProfile profile,
  required String today,
}) {
  final override = _curatedRules[curatedSlug];
  final rule = override ?? _rules[productTypeId] ?? _rules['other']!;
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
  if (override == null && productTypeId == 'other') {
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
      final age = profile.age!;
      final soft = (rule.softMinAge != null && rule.minAge != null && age < rule.minAge! && age >= rule.softMinAge!) ||
          (rule.softMaxAge != null && rule.maxAge != null && age > rule.maxAge! && age <= rule.softMaxAge!);
      if (soft) {
        unknowns.add("연령 예외 확인 필요 (대상: $range, ${rule.softAgeReason ?? '예외 기준 있음'})");
      } else {
        fails.add('연령 기준 미충족 (대상: $range)');
      }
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
  if (rule.annualIncome != null) {
    final income = _checkAnnualIncome(rule.annualIncome!, profile);
    fails.addAll(income.fails);
    unknowns.addAll(income.unknowns);
  }
  if (rule.needsReview != null) unknowns.add(rule.needsReview!);
  if (fails.isNotEmpty) return FinanceEligibilityResult(verdict: 'ineligible', reasons: fails, notes: notes);
  if (unknowns.isNotEmpty) return FinanceEligibilityResult(verdict: 'check', reasons: unknowns, notes: notes);
  return FinanceEligibilityResult(verdict: 'eligible', reasons: [rule.eligibleReason ?? '입력하신 조건이 일반 청년 정책 기준을 충족합니다.'], notes: notes);
}

/// 판정 한글 라벨
String financeVerdictLabel(String verdict) => switch (verdict) {
  'eligible' => '신청 가능',
  'ineligible' => '신청 불가',
  _ => '조건 확인 필요',
};
