import type { ProductTypeId } from "../enums";
import {
  BUTIMOK_EXCEPTION_INCOME_WON,
  BUTIMOK_INCOME_WON,
  BUTIMOK_NEWLYWED_INCOME_WON,
  SAVINGS_DEDUCTION_INCOME_WON,
  YOUTH_DREAM_INCOME_WON,
  YOUTH_MAX_AGE,
  YOUTH_MIN_AGE,
} from "./standards";

/** 연소득 상한(원). 월 소득 × 12 로 비교한다. */
export interface AnnualIncomeRule {
  limitWon: number; // 기본 상한
  exceptionLimitWon?: number; // 예외 대상이면 적용될 수 있는 상한. 이 구간은 확인 필요
  exceptionReason?: string; // 예외 상한 안내
  newlywedLimitWon?: number; // 신혼가구 상한
  personal?: boolean; // 본인 소득 기준이라 다인 가구 합산 소득 초과는 확인 필요로 두는지
  requiresIncome?: boolean; // 소득 증빙이 필요한지
}

/** 제도 유형별 자격 규칙. */
export interface ProductTypeRule {
  minAge?: number; // 최소 나이
  maxAge?: number; // 최대 나이
  softMinAge?: number; // 이 나이부터 minAge 미만까지는 확인 필요
  softMaxAge?: number; // maxAge 초과부터 이 나이까지는 확인 필요
  softAgeReason?: string; // 경계 연령 안내
  requiresYouth?: boolean; // 청년 필수 여부
  requiresHomeless?: boolean; // 무주택 필수 여부
  requiresResidenceMatch?: boolean; // 거주 지역 일치 필요 여부
  incomePercent?: number; // 소득 비율(%)
  annualIncome?: AnnualIncomeRule; // 연소득 상한
  needsReview?: string; // 다른 조건을 충족해도 확인이 필요한 사유
  eligibleReason?: string; // 충족 시 사유
  alwaysCheck?: string; // 항상 확인할 안내
}

/** 제도 유형별 참고용 자격 기준 */
export const PRODUCT_TYPE_RULES: Record<ProductTypeId, ProductTypeRule> = {
  jeonse_loan: {
    minAge: YOUTH_MIN_AGE,
    maxAge: YOUTH_MAX_AGE,
    requiresYouth: true,
    requiresHomeless: true,
    incomePercent: 100,
    alwaysCheck: "전세·주택자금 대출은 LTV·DSR·보유주택·연소득 기준이 금융사·상품마다 다릅니다.",
  },
  lease_deposit: {
    minAge: YOUTH_MIN_AGE,
    maxAge: YOUTH_MAX_AGE,
    requiresYouth: true,
    requiresHomeless: true,
    incomePercent: 100,
    alwaysCheck: "임대보증금 대출·지원은 임차보증금·소득·무주택 요건을 기관 공식 안내에서 확인하세요.",
  },
  housing_savings: {
    minAge: 19,
    maxAge: 39,
    requiresYouth: true,
    alwaysCheck: "청약·주택저축은 가입 기간·순위·무주택 요건이 다릅니다.",
  },
  guarantee: {
    minAge: YOUTH_MIN_AGE,
    maxAge: YOUTH_MAX_AGE,
    requiresYouth: true,
    alwaysCheck: "보증·보증보험은 보증한도·신용·채무 조건이 있습니다.",
  },
  tax_benefit: {
    requiresYouth: false,
    incomePercent: 120,
    alwaysCheck: "세금·소득공제는 소득·주택 보유·공제 한도가 다릅니다.",
  },
  other: {
    alwaysCheck: "제도 유형을 특정할 수 없어 기관 공식 안내 확인이 필요합니다.",
  },
};

const PRODUCT_ELIGIBLE = "입력하신 조건이 이 상품의 기본 기준을 충족합니다.";

const BUTIMOK_INCOME: AnnualIncomeRule = {
  limitWon: BUTIMOK_INCOME_WON,
  exceptionLimitWon: BUTIMOK_EXCEPTION_INCOME_WON,
  exceptionReason: "2자녀 이상·혁신도시 이전 공공기관 종사자 등은 6,000만원까지 가능",
  newlywedLimitWon: BUTIMOK_NEWLYWED_INCOME_WON,
};

const BUTIMOK_NOTE = "부부합산 연소득 5,000만원 이하(신혼가구 7,500만원), 순자산 3.74억원 이하(2027년) 무주택 세대주가 대상입니다.";

/** 큐레이션 상품별 자격 규칙. 키는 curated slug. */
export const CURATED_PRODUCT_RULES: Record<string, ProductTypeRule> = {
  "hf-youth-jeonse": {
    minAge: 19,
    maxAge: 34,
    softMaxAge: 39,
    softAgeReason: "중소·중견기업 재직자 등은 병역 기간만큼 최대 만 39세까지 연장 가능",
    requiresHomeless: true,
    annualIncome: BUTIMOK_INCOME,
    eligibleReason: PRODUCT_ELIGIBLE,
    alwaysCheck: BUTIMOK_NOTE,
  },
  "butimok-loan": {
    minAge: 19,
    requiresHomeless: true,
    annualIncome: BUTIMOK_INCOME,
    eligibleReason: PRODUCT_ELIGIBLE,
    alwaysCheck: BUTIMOK_NOTE,
  },
  "youth-cheongyak": {
    minAge: 19,
    maxAge: 34,
    softMaxAge: 40,
    softAgeReason: "병역 이행 기간(최대 6년)을 빼고 계산한 나이가 만 34세 이하면 가입 가능",
    requiresHomeless: true,
    annualIncome: { limitWon: YOUTH_DREAM_INCOME_WON, personal: true, requiresIncome: true },
    eligibleReason: PRODUCT_ELIGIBLE,
    alwaysCheck: "직전 과세기간 연소득 7,000만원 이하인 무주택자가 대상입니다. 비과세 혜택은 별도 요건이 있습니다.",
  },
  "cheongyak-savings": {
    eligibleReason: "나이·소득·주택 소유와 관계없이 가입할 수 있습니다(1인 1계좌).",
    alwaysCheck: "청약 순위는 가입 기간·납입 횟수·무주택 여부에 따라 달라집니다.",
  },
  "hug-deposit-loan": {
    needsReview: "나이·소득 공통 제한은 없으며, 보증금·주택 가격·계약 기간 등 상품별 요건 확인이 필요합니다",
    alwaysCheck: "HUG 보증 가입 가능 여부와 보증료는 상품별 안내에서 확인하세요.",
  },
  "hf-guarantee": {
    needsReview: "나이·소득 공통 제한은 없으며, 상품별 보증 한도·신용·채무 조건 확인이 필요합니다",
    alwaysCheck: "HF 보증 조건은 상품마다 다릅니다.",
  },
  "income-tax-deduction": {
    requiresHomeless: true,
    annualIncome: { limitWon: SAVINGS_DEDUCTION_INCOME_WON, requiresIncome: true },
    eligibleReason: PRODUCT_ELIGIBLE,
    alwaysCheck: "총급여 7,000만원 이하인 무주택 세대주(또는 그 배우자) 근로자가 대상입니다. 다음 해 2월 말까지 은행에 무주택확인서를 내야 합니다.",
  },
  "local-jeonse-support": {
    minAge: 19,
    maxAge: 34,
    softMinAge: 18,
    softMaxAge: 49,
    softAgeReason: "지자체마다 청년 연령 기준이 다름",
    requiresHomeless: true,
    needsReview: "소득 기준과 모집 기간은 거주지 지자체 공고에서 확인이 필요합니다",
    alwaysCheck: "지자체 전·월세 지원은 거주지·연령·소득 요건이 공고마다 다릅니다.",
  },
};

/** curated 출처의 slug 로 상품별 규칙을 찾는다. 없으면 undefined. */
export function curatedRuleFor(item: {
  mergeKey?: string;
  sources?: readonly { source: string; externalId: string }[];
}): ProductTypeRule | undefined {
  const slug =
    item.sources?.find((s) => s.source === "curated")?.externalId ??
    (item.mergeKey?.startsWith("curated:") ? item.mergeKey.slice("curated:".length) : undefined);
  return slug !== undefined && Object.hasOwn(CURATED_PRODUCT_RULES, slug) ? CURATED_PRODUCT_RULES[slug] : undefined;
}

export { YOUTH_MIN_AGE, YOUTH_MAX_AGE };
