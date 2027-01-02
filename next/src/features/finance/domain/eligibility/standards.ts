/**
 * 청년 정책 자격 판정 참고 기준표. 공고·정책마다 다르므로 참고용이다.
 */
export const STANDARDS_YEAR = 2026;

/** 표에 있는 최대 가구원수. 이보다 많으면 8인으로 본다. */
export const MAX_HOUSEHOLD_SIZE = 8;

/** 전년도 도시근로자 가구원수별 가구당 월평균소득 100% (원). 1인 ~ 8인 */
export const URBAN_WORKER_INCOME_100: readonly number[] = [
  3_813_363, 5_866_270, 8_168_429, 8_802_202, 9_326_985, 9_906_263, 10_485_541, 11_064_819,
];

/** 청년 최대 나이 */
export const YOUTH_MAX_AGE = 39;
/** 청년 최소 나이 */
export const YOUTH_MIN_AGE = 19;

/** 버팀목 전세자금 부부합산 연소득 상한(원). 주택도시기금 안내 기준. */
export const BUTIMOK_INCOME_WON = 50_000_000;
/** 버팀목 2자녀 이상 등 예외 연소득 상한(원). */
export const BUTIMOK_EXCEPTION_INCOME_WON = 60_000_000;
/** 버팀목 신혼가구 연소득 상한(원). */
export const BUTIMOK_NEWLYWED_INCOME_WON = 75_000_000;
/** 청년 주택드림 청약통장 연소득 상한(원). 2026-11-30 상품 기준. */
export const YOUTH_DREAM_INCOME_WON = 70_000_000;
/** 주택마련저축 소득공제 총급여 상한(원). */
export const SAVINGS_DEDUCTION_INCOME_WON = 70_000_000;

/** 가구원수를 표 범위(1~8)로 맞춘다. */
export function clampHouseholdSize(size: number): number {
  return Math.min(MAX_HOUSEHOLD_SIZE, Math.max(1, Math.floor(size)));
}

/** 가구원수별 기준 소득 100% (원) */
export function baseIncomeWon(size: number): number {
  return URBAN_WORKER_INCOME_100[clampHouseholdSize(size) - 1]!;
}

/** 1인 가구는 +20%p, 2인 가구는 +10%p 가산해 적용한다. */
export function smallHouseholdBonusPercent(size: number): number {
  const s = clampHouseholdSize(size);
  return s === 1 ? 20 : s === 2 ? 10 : 0;
}

/** 소득 상한(월, 원). percent 는 도시근로자 100% 대비 비율. */
export function incomeLimitWon(percent: number, size: number, smallHouseholdBonus: boolean): number {
  const effective = percent + (smallHouseholdBonus ? smallHouseholdBonusPercent(size) : 0);
  return Math.round((baseIncomeWon(size) * effective) / 100);
}

/** 1,234,567 → "1,234,567원" */
export function formatWon(value: number): string {
  return `${Math.round(value).toLocaleString("en-US")}원`;
}
