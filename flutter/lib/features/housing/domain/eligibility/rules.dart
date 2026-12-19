import 'standards.dart';

/// 청년 · 신혼부부 · 대학생 계층
enum ApplicantGroup { youth, newlywed, student }

/// 소득 상한 규칙
class IncomeRule {
  const IncomeRule({
    required this.base,
    required this.percent,
    required this.smallHouseholdBonus,
    this.dualIncomePercent,
  });

  final IncomeBase base; // 기준 값
  final int percent; // 비율(%)
  final int? dualIncomePercent; // 맞벌이 소득 비율(%)
  final bool smallHouseholdBonus; // 소가구 가산
}

/// 자산 상한 규칙
class AssetRule {
  const AssetRule({this.totalWon, this.carWon});

  final int? totalWon; // 총액(원)
  final int? carWon; // 자동차 가액(원)
}

/// 소득·자산 규칙
class MoneyRule {
  const MoneyRule({this.income, this.assets});

  final IncomeRule? income; // 소득 기준
  final AssetRule? assets; // 자산 기준
}

/// 공급유형별 자격 규칙
class SupplyRule {
  const SupplyRule({
    required this.requiresHomeless,
    this.minAge,
    this.maxAge,
    this.requiresUnmarried,
    this.anyOfGroups,
    this.money,
    this.groupMoney,
    this.requiresSubscriptionAccount,
    this.alwaysCheck,
  });

  final int? minAge; // 최소 나이
  final int? maxAge; // 최대 나이
  final bool requiresHomeless; // 무주택 필수 여부
  final bool? requiresUnmarried; // 미혼 필수 여부
  final List<ApplicantGroup>? anyOfGroups; // 해당하면 되는 대상 그룹
  final MoneyRule? money; // 소득·자산 규칙
  final Map<ApplicantGroup, MoneyRule>? groupMoney; // 그룹별 소득·자산 규칙
  final bool? requiresSubscriptionAccount; // 청약통장 필수 여부
  final String? alwaysCheck; // 항상 확인할 안내
}

/// 청년 최소 나이
const youthMin = 19;

/// 청년 최대 나이
const youthMax = 39;

const _standardAssets = AssetRule(totalWon: 345000000, carWon: carLimitWon);

/// 공급유형별 자격 규칙
const supplyRules = <String, SupplyRule>{
  'happy_housing': SupplyRule(
    requiresHomeless: true,
    anyOfGroups: [ApplicantGroup.youth, ApplicantGroup.newlywed, ApplicantGroup.student],
    groupMoney: {
      ApplicantGroup.youth: MoneyRule(
        income: IncomeRule(base: IncomeBase.urbanWorker, percent: 100, smallHouseholdBonus: true),
        assets: AssetRule(totalWon: 251000000, carWon: carLimitWon),
      ),
      ApplicantGroup.newlywed: MoneyRule(
        income: IncomeRule(base: IncomeBase.urbanWorker, percent: 100, dualIncomePercent: 120, smallHouseholdBonus: true),
        assets: _standardAssets,
      ),
      ApplicantGroup.student: MoneyRule(
        income: IncomeRule(base: IncomeBase.urbanWorker, percent: 100, smallHouseholdBonus: true),
        assets: AssetRule(totalWon: 108000000, carWon: 0),
      ),
    },
    alwaysCheck: '대학생은 본인과 부모의 소득을 합산하고, 소득·자산 산정 방식과 우선공급 기준은 공고문에서 확인하세요.',
  ),
  'youth_purchase_rental': SupplyRule(
    minAge: youthMin,
    maxAge: youthMax,
    requiresHomeless: true,
    requiresUnmarried: true,
    money: MoneyRule(income: IncomeRule(base: IncomeBase.urbanWorker, percent: 100, smallHouseholdBonus: true), assets: _standardAssets),
    alwaysCheck:
        '순위별 기준이 다릅니다(1순위 수급자·차상위·한부모는 자산 검증 없음, 3순위는 본인 소득·총자산 2억 5,100만원 이하). 공고문에서 확인하세요.',
  ),
  'national_rental': SupplyRule(
    requiresHomeless: true,
    money: MoneyRule(income: IncomeRule(base: IncomeBase.urbanWorker, percent: 70, smallHouseholdBonus: true), assets: _standardAssets),
    alwaysCheck: '전용면적별로 소득 기준이 다르고(50㎡ 미만 50%, 60㎡ 초과 100%) 지역 우선공급 요건이 있습니다. 공고문에서 확인하세요.',
  ),
  'permanent_rental': SupplyRule(
    requiresHomeless: true,
    money: MoneyRule(
      income: IncomeRule(base: IncomeBase.urbanWorker, percent: 50, smallHouseholdBonus: true),
      assets: AssetRule(totalWon: 245000000, carWon: carLimitWon),
    ),
    alwaysCheck: '생계·의료급여 수급자 등 우선 대상 요건을 공고문에서 확인하세요.',
  ),
  'jeonse_rental': SupplyRule(
    minAge: youthMin,
    maxAge: youthMax,
    requiresHomeless: true,
    requiresUnmarried: true,
    money: MoneyRule(income: IncomeRule(base: IncomeBase.urbanWorker, percent: 100, smallHouseholdBonus: true), assets: _standardAssets),
    alwaysCheck: '청년 전세임대는 소득 순위·자산 기준 및 전세 계약 가능 주택 요건을 확인하세요.',
  ),
  'integrated_public_rental': SupplyRule(
    requiresHomeless: true,
    money: MoneyRule(
      income: IncomeRule(base: IncomeBase.median, percent: 150, dualIncomePercent: 180, smallHouseholdBonus: true),
      assets: _standardAssets,
    ),
    alwaysCheck: '기준 중위소득 100% 이하는 우선공급, 150% 이하는 일반공급입니다. 계층별 요건은 공고문에서 확인하세요.',
  ),
  'long_term_jeonse': SupplyRule(
    requiresHomeless: true,
    money: MoneyRule(income: IncomeRule(base: IncomeBase.urbanWorker, percent: 100, smallHouseholdBonus: false)),
    alwaysCheck: '장기전세는 소득·자산·청약통장 요건이 공고별로 다르므로 공고문을 확인하세요.',
  ),
  'purchase_rental': SupplyRule(
    requiresHomeless: true,
    money: MoneyRule(income: IncomeRule(base: IncomeBase.urbanWorker, percent: 70, smallHouseholdBonus: true), assets: _standardAssets),
    alwaysCheck: '일반 매입임대는 수급자·한부모·청년 등 계층별 요건이 다르므로 공고문을 확인하세요.',
  ),
  'public_rental': SupplyRule(
    requiresHomeless: true,
    alwaysCheck: '10년·50년 공공임대는 소득·자산 기준과 우선공급 대상이 공고마다 다르므로 공고문을 확인하세요.',
  ),
  'public_support_rental': SupplyRule(
    minAge: 19,
    requiresHomeless: true,
    alwaysCheck: '특별공급(청년·신혼 등) 소득/자산 기준과 청약통장 요건을 공고문에서 확인하세요.',
  ),
  'private_rental': SupplyRule(
    minAge: 19,
    requiresHomeless: false,
    alwaysCheck: '민간임대는 사업자별 모집 조건이 다르므로 공고문을 확인하세요.',
  ),
  'public_sale': SupplyRule(
    minAge: 19,
    requiresHomeless: true,
    requiresSubscriptionAccount: true,
    alwaysCheck: '청약통장 가입기간·납입횟수, 자산·소득 기준을 공고문에서 확인하세요.',
  ),
  'private_sale': SupplyRule(
    minAge: 19,
    requiresHomeless: false,
    requiresSubscriptionAccount: true,
    alwaysCheck: '청약통장 가입기간·납입횟수·거주지역·특별공급 요건을 청약홈 공고문에서 확인하세요.',
  ),
  'newlywed_hope_town': SupplyRule(
    requiresHomeless: true,
    requiresUnmarried: false,
    anyOfGroups: [ApplicantGroup.newlywed],
    money: MoneyRule(income: IncomeRule(base: IncomeBase.urbanWorker, percent: 130, smallHouseholdBonus: false)),
    requiresSubscriptionAccount: true,
    alwaysCheck: '혼인기간/자녀 요건, 자산 기준, 청약통장 요건을 공고문에서 확인하세요.',
  ),
  'other': SupplyRule(
    requiresHomeless: false,
    alwaysCheck: '공급유형을 알 수 없어 공고문 확인이 필요합니다.',
  ),
};
