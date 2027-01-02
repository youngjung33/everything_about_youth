import type { IsoDate } from "@/common/domain/date";
import { getSchemeStatus, type FinanceScheme } from "../scheme";
import { isProfileEmpty, type ApplicantProfile } from "./applicant";
import { PRODUCT_TYPE_RULES, YOUTH_MAX_AGE, YOUTH_MIN_AGE, curatedRuleFor, type AnnualIncomeRule } from "./rules";
import { STANDARDS_YEAR, formatWon, incomeLimitWon } from "./standards";
import type { ProductTypeId } from "../enums";

/** 자격 판정 결과 코드. */
export type EligibilityVerdict = "eligible" | "check" | "ineligible";

/** 자격 판정 한글 라벨. */
export const VERDICT_LABELS: Record<EligibilityVerdict, string> = {
  eligible: "신청 가능",
  check: "조건 확인 필요",
  ineligible: "신청 불가",
};

/** 자격 판정 결과와 사유. */
export interface EligibilityResult {
  verdict: EligibilityVerdict; // 판정 코드
  reasons: string[]; // 판정 사유
  notes: string[]; // 추가 안내
}

/** 일반 자격 판정이 다루지 않는 기준. 법적 단정이 아니라 안내 문장이다. */
export const FINANCE_UNJUDGED_NOTE =
  "이번 판정에 넣지 않은 기준: LTV·DSR, 신용·기존 대출, 청약 가입기간·납입횟수. 기관 안내가 우선합니다.";

/** 판정 중간 결과. */
interface Outcome {
  fails: string[]; // 탈락 사유
  unknowns: string[]; // 확인이 필요한 항목
}

/** 소득 기준을 판정한다. */
function checkIncome(percent: number, profile: ApplicantProfile): Outcome {
  const out: Outcome = { fails: [], unknowns: [] };
  const { householdSize: size, monthlyIncomeWon: income } = profile;
  if (size !== undefined && income !== undefined) {
    const limit = incomeLimitWon(percent, size, true);
    if (income > limit) {
      out.fails.push(`소득 기준 초과 (도시근로자 ${size}인 가구 월 ${formatWon(limit)} 이하, 입력 ${formatWon(income)})`);
    }
    return out;
  }
  if (profile.incomeRatioPercent !== undefined) {
    if (profile.incomeRatioPercent > percent) out.fails.push(`소득 기준 초과 (기준: 도시근로자 ${percent}% 이하)`);
    return out;
  }
  if (size === undefined) out.unknowns.push(`가구원수 입력 필요 (기준: 도시근로자 ${percent}% 이하)`);
  if (income === undefined) out.unknowns.push(`월 소득 입력 필요 (기준: 도시근로자 ${percent}% 이하)`);
  return out;
}

/** 연소득 상한을 판정한다. 예외가 있는 구간은 확인 필요로 둔다. */
function checkAnnualIncome(rule: AnnualIncomeRule, profile: ApplicantProfile): Outcome {
  const out: Outcome = { fails: [], unknowns: [] };
  const newlywed = rule.newlywedLimitWon !== undefined && profile.isNewlywed === true;
  const limit = newlywed ? rule.newlywedLimitWon! : rule.limitWon;
  if (profile.monthlyIncomeWon === undefined) {
    out.unknowns.push(`월 소득 입력 필요 (기준: 연 ${formatWon(limit)} 이하)`);
    return out;
  }
  const annual = profile.monthlyIncomeWon * 12;
  if (rule.requiresIncome && annual <= 0) {
    out.unknowns.push("소득 요건 확인 필요 (소득이 있어야 대상이 되며, 세부 요건은 기관 안내 확인)");
    return out;
  }
  if (annual <= limit) return out;
  const detail = `기준: 연 ${formatWon(limit)} 이하, 입력 환산 연 ${formatWon(annual)}`;
  if (rule.exceptionLimitWon !== undefined && annual <= rule.exceptionLimitWon) {
    out.unknowns.push(`소득 예외 대상 확인 필요 (${detail}, ${rule.exceptionReason ?? "예외 기준 있음"})`);
  } else if (
    rule.newlywedLimitWon !== undefined &&
    annual <= rule.newlywedLimitWon &&
    profile.isNewlywed === undefined &&
    profile.isMarried !== false
  ) {
    out.unknowns.push(`신혼부부 여부 입력 필요 (신혼가구는 연 ${formatWon(rule.newlywedLimitWon)} 이하)`);
  } else if (rule.personal && (profile.householdSize ?? 1) > 1) {
    out.unknowns.push(`본인 소득 확인 필요 (${detail}, 가구 합산이 아닌 본인 소득 기준)`);
  } else {
    out.fails.push(`소득 기준 초과 (${detail})`);
  }
  return out;
}

/** 판정 입력. curated 출처가 있으면 상품별 규칙을 쓴다. */
export type EligibilityTarget = Pick<FinanceScheme, "productTypeId" | "applicationStart" | "applicationEnd" | "regions"> &
  Partial<Pick<FinanceScheme, "mergeKey" | "sources">>;

/**
 * 금융·자금 상품와 신청자 조건으로 신청 가능 여부를 판정한다. (순수 함수)
 *  - 하나라도 명확히 불충족 → ineligible
 *  - 불충족은 없지만 입력이 비어 판정 불가 → check
 *  - 모두 충족 → eligible
 */
export function evaluateEligibility(
  program: EligibilityTarget,
  profile: ApplicantProfile,
  today: IsoDate,
): EligibilityResult {
  const override = curatedRuleFor(program);
  const rule = override ?? PRODUCT_TYPE_RULES[program.productTypeId];
  const notes = rule.alwaysCheck ? [rule.alwaysCheck] : [];
  notes.push(FINANCE_UNJUDGED_NOTE);
  if (rule.incomePercent) {
    notes.push(`${STANDARDS_YEAR}년 도시근로자 소득 기준표로 판정했습니다. 세부 조건은 기관 공식 안내가 우선합니다.`);
  }
  const fails: string[] = [];
  const unknowns: string[] = [];

  if (getSchemeStatus(program, today) === "closed") {
    return { verdict: "ineligible", reasons: ["신청이 마감되었습니다."], notes };
  }

  if (!override && program.productTypeId === "other") {
    return { verdict: "check", reasons: ["정책 분류를 알 수 없어 자격을 판정할 수 없습니다."], notes };
  }

  if (isProfileEmpty(profile)) {
    return { verdict: "check", reasons: ["'내 조건'을 입력하면 신청 가능 여부를 판정합니다."], notes };
  }

  if (rule.requiresYouth) {
    if (profile.age === undefined) {
      unknowns.push(`나이 입력 필요 (청년: 만 ${YOUTH_MIN_AGE}~${YOUTH_MAX_AGE}세)`);
    } else if (profile.age < YOUTH_MIN_AGE || profile.age > YOUTH_MAX_AGE) {
      fails.push(`청년 연령 기준 미충족 (만 ${YOUTH_MIN_AGE}~${YOUTH_MAX_AGE}세)`);
    }
  }

  if (rule.minAge !== undefined || rule.maxAge !== undefined) {
    const range = `만 ${rule.minAge ?? 0}세${rule.maxAge !== undefined ? ` ~ ${rule.maxAge}세` : " 이상"}`;
    if (profile.age === undefined) unknowns.push(`나이 입력 필요 (대상: ${range})`);
    else if (
      (rule.minAge !== undefined && profile.age < rule.minAge) ||
      (rule.maxAge !== undefined && profile.age > rule.maxAge)
    ) {
      const soft =
        (rule.softMinAge !== undefined && rule.minAge !== undefined && profile.age < rule.minAge && profile.age >= rule.softMinAge) ||
        (rule.softMaxAge !== undefined && rule.maxAge !== undefined && profile.age > rule.maxAge && profile.age <= rule.softMaxAge);
      if (soft) unknowns.push(`연령 예외 확인 필요 (대상: ${range}, ${rule.softAgeReason ?? "예외 기준 있음"})`);
      else fails.push(`연령 기준 미충족 (대상: ${range})`);
    }
  }

  if (rule.requiresHomeless && profile.isHomeless === false) {
    fails.push("무주택 요건을 충족하지 않습니다");
  }
  if (rule.requiresHomeless && profile.isHomeless === undefined) {
    unknowns.push("무주택 여부 입력 필요");
  }

  if (rule.requiresResidenceMatch && program.regions.length > 0) {
    if (profile.residenceSido === undefined) {
      unknowns.push("거주 시도 입력 필요 (지역 한정 정책)");
    } else if (!program.regions.some((r) => r.sido === profile.residenceSido)) {
      fails.push("거주 지역이 정책 대상 지역과 다릅니다");
    }
  }

  if (rule.incomePercent) {
    const income = checkIncome(rule.incomePercent, profile);
    fails.push(...income.fails);
    unknowns.push(...income.unknowns);
  }

  if (rule.annualIncome) {
    const income = checkAnnualIncome(rule.annualIncome, profile);
    fails.push(...income.fails);
    unknowns.push(...income.unknowns);
  }

  if (rule.needsReview) unknowns.push(rule.needsReview);

  if (fails.length > 0) return { verdict: "ineligible", reasons: fails, notes };
  if (unknowns.length > 0) return { verdict: "check", reasons: unknowns, notes };
  return { verdict: "eligible", reasons: [rule.eligibleReason ?? "입력하신 조건이 일반 청년 정책 기준을 충족합니다."], notes };
}

/** 분류에 해당하는 자격 규칙을 고른다. */
export function ruleForCategory(productTypeId: ProductTypeId) {
  return PRODUCT_TYPE_RULES[productTypeId];
}
