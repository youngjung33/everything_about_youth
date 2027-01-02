import type { IsoDate } from "@/common/domain/date";
import { getJobPostingStatus, type JobPosting } from "../job-posting";
import { isProfileEmpty, type ApplicantProfile } from "./applicant";
import { HIRE_TYPE_RULES, YOUTH_MAX_AGE, YOUTH_MIN_AGE, curatedRuleFor } from "./rules";
import type { HireTypeId } from "../enums";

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
export const JOBS_UNJUDGED_NOTE =
  "이번 판정에 넣지 않은 기준: 학력, 경력, 가점, 전형 일정. 공고문이 우선합니다.";

/** 판정 입력. curated 출처가 있으면 항목별 규칙을 먼저 찾는다. */
export type EligibilityTarget = Pick<JobPosting, "hireTypeId" | "applicationStart" | "applicationEnd" | "regions"> &
  Partial<Pick<JobPosting, "mergeKey" | "sources">>;

/**
 * 채용 공고와 신청자 조건으로 신청 가능 여부를 판정한다. (순수 함수)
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
  const rule = override ?? HIRE_TYPE_RULES[program.hireTypeId];
  const notes = rule.alwaysCheck ? [rule.alwaysCheck] : [];
  notes.push(JOBS_UNJUDGED_NOTE);
  const fails: string[] = [];
  const unknowns: string[] = [];

  if (getJobPostingStatus(program, today) === "closed") {
    return { verdict: "ineligible", reasons: ["신청이 마감되었습니다."], notes };
  }

  if (!override && program.hireTypeId === "other") {
    return { verdict: "check", reasons: ["채용 유형을 알 수 없어 자격을 판정할 수 없습니다."], notes };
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
        rule.softOutside ||
        (rule.softMinAge !== undefined && rule.minAge !== undefined && profile.age < rule.minAge && profile.age >= rule.softMinAge) ||
        (rule.softMaxAge !== undefined && rule.maxAge !== undefined && profile.age > rule.maxAge && profile.age <= rule.softMaxAge);
      if (soft) unknowns.push(`연령 예외 확인 필요 (대상: ${range}, ${rule.softAgeReason ?? "예외 기준 있음"})`);
      else fails.push(`연령 기준 미충족 (대상: ${range})`);
    }
  }

  if (rule.requiresResidenceMatch && program.regions.length > 0) {
    if (profile.residenceSido === undefined) {
      unknowns.push("거주 시도 입력 필요 (지역 한정 채용)");
    } else if (!program.regions.some((r) => r.sido === profile.residenceSido)) {
      fails.push("거주 지역이 공고 대상 지역과 다릅니다");
    }
  }

  if (rule.needsReview) unknowns.push(rule.needsReview);

  if (fails.length > 0) return { verdict: "ineligible", reasons: fails, notes };
  if (unknowns.length > 0) return { verdict: "check", reasons: unknowns, notes };
  return { verdict: "eligible", reasons: ["입력하신 조건이 이 공고의 일반 기준을 충족합니다."], notes };
}

/** 분류에 해당하는 자격 규칙을 고른다. */
export function ruleForCategory(hireTypeId: HireTypeId) {
  return HIRE_TYPE_RULES[hireTypeId];
}
