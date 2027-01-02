import type { CategoryId } from "../enums";
import { YOUTH_MAX_AGE, YOUTH_MIN_AGE } from "./standards";

/** 혜택 분류별 자격 규칙. */
export interface CategoryRule {
  minAge?: number; // 최소 나이
  maxAge?: number; // 최대 나이
  /** 청년(19~39) 대상 여부 */
  requiresYouth?: boolean; // 청년 필수 여부
  /** 거주 지역이 정책 지역과 같아야 하는지(미입력 시 확인 필요) */
  requiresResidenceMatch?: boolean; // 거주 지역 일치 필요 여부
  /** 도시근로자 월평균소득 대비 상한(%). 없으면 소득 검증 안 함 */
  incomePercent?: number; // 소득 비율(%)
  softMaxAge?: number; // maxAge 초과부터 이 나이까지는 확인 필요
  softAgeReason?: string; // 경계 연령 안내
  requiresHomeless?: boolean; // 무주택 필수 여부
  needsReview?: string; // 다른 조건을 충족해도 확인이 필요한 사유
  alwaysCheck?: string; // 항상 확인할 안내
}

/** 큐레이션 정책별 자격 규칙. 키는 curated slug. */
export const CURATED_PROGRAM_RULES: Record<string, CategoryRule> = {
  "national-employment-support": {
    minAge: 15,
    maxAge: 69,
    needsReview: "취업 상태·소득·재산에 따른 참여 유형은 고용24나 고용센터에서 확인이 필요합니다",
    alwaysCheck: "15~34세 청년은 청년첫취업지원으로 참여할 수 있습니다(병역 기간 가산 최대 37세).",
  },
  "youth-rent-support": {
    minAge: 18,
    maxAge: 34,
    softMaxAge: 37,
    softAgeReason: "군 복무 기간만큼 최대 37세까지 연장 가능",
    requiresHomeless: true,
    needsReview: "소득·재산 기준과 모집 기간은 해당 연도 공고에서 확인이 필요합니다",
    alwaysCheck: "부모와 따로 사는 무주택 청년이 대상입니다.",
  },
  "youth-tomorrow-savings": {
    minAge: 15,
    maxAge: 39,
    needsReview: "근로·사업소득, 가구 소득인정액, 모집 기간은 해당 연도 공고에서 확인이 필요합니다",
    alwaysCheck: "기준 중위소득 50% 이하 가구의 일하는 청년이 대상입니다.",
  },
};

/** curated 출처의 slug 로 정책별 규칙을 찾는다. 없으면 undefined. */
export function curatedRuleFor(item: {
  sources?: readonly { source: string; externalId: string }[];
}): CategoryRule | undefined {
  const slug = item.sources?.find((s) => s.source === "curated")?.externalId;
  return slug !== undefined && Object.hasOwn(CURATED_PROGRAM_RULES, slug) ? CURATED_PROGRAM_RULES[slug] : undefined;
}

/** 분야별 일반적인 청년 정책 기준(참고용). */
export const CATEGORY_RULES: Record<CategoryId, CategoryRule> = {
  housing: {
    minAge: YOUTH_MIN_AGE,
    maxAge: YOUTH_MAX_AGE,
    requiresYouth: true,
    incomePercent: 100,
    alwaysCheck: "주거 지원은 무주택·소득·자산 기준이 정책마다 다릅니다. 기관 공식 안내에서 확인하세요.",
  },
  employment: {
    minAge: YOUTH_MIN_AGE,
    maxAge: YOUTH_MAX_AGE,
    requiresYouth: true,
    alwaysCheck: "취업·교육 연계 정책은 학력·경력 요건이 다릅니다. 기관 공식 안내에서 확인하세요.",
  },
  finance: {
    minAge: YOUTH_MIN_AGE,
    maxAge: YOUTH_MAX_AGE,
    requiresYouth: true,
    incomePercent: 120,
    alwaysCheck: "금융·세금 혜택은 소득·채무 조건이 다릅니다. 기관 공식 안내에서 확인하세요.",
  },
  welfare: {
    requiresYouth: false,
    alwaysCheck: "복지 정책은 대상 계층·가구 유형이 다양합니다. 기관 공식 안내에서 확인하세요.",
  },
  education: {
    minAge: YOUTH_MIN_AGE,
    maxAge: 34,
    requiresYouth: true,
    alwaysCheck: "교육·장학 정책은 학적·성적 요건이 있습니다. 기관 공식 안내에서 확인하세요.",
  },
  startup: {
    minAge: YOUTH_MIN_AGE,
    maxAge: 39,
    requiresYouth: true,
    alwaysCheck: "창업 지원은 사업자 등록·업력 조건이 있습니다. 기관 공식 안내에서 확인하세요.",
  },
  other: {
    alwaysCheck: "정책 분류를 알 수 없어 기관 공식 안내 확인이 필요합니다.",
  },
};

export { YOUTH_MIN_AGE, YOUTH_MAX_AGE };
