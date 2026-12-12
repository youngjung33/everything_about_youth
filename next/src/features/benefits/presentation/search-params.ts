import type { ApplicantProfile } from "@/features/benefits/domain/eligibility/applicant";
import { isProfileEmpty } from "@/features/benefits/domain/eligibility/applicant";
import { MAX_HOUSEHOLD_SIZE } from "@/features/benefits/domain/eligibility/standards";
import type { EligibilityVerdict } from "@/features/benefits/domain/eligibility/evaluate";
import { CATEGORY_IDS, PROGRAM_STATUSES, type CategoryId, type ProgramStatus } from "@/features/benefits/domain/enums";
import { SIDO_LIST, type Sido } from "@/common/domain/region";
import type { ProgramSort } from "@/features/benefits/application/ports/program-repository";
import type { ProgramFilters } from "@/features/benefits/application/use-cases/search-programs";

/** URL 검색 파라미터 원본. */
export type RawSearchParams = Record<string, string | string[] | undefined>;

/**
 * API·앱이 보내는 '내 조건' 파라미터 키
 * residence: 거주 시도 (benefits 지역 한정 정책용)
 */
export const PROFILE_KEYS = [
  "age",
  "home",
  "married",
  "newlywed",
  "student",
  "household",
  "monthly",
  "dual",
  "asset",
  "car",
  "income",
  "residence",
] as const;

/** 금액 입력 상한(만원) */
const MAX_MONTHLY_INCOME_MAN = 100_000;
const MAX_ASSET_MAN = 10_000_000;
/** 자격 판정 필터 값. */
export const VERDICTS: EligibilityVerdict[] = ["eligible", "check", "ineligible"];

/** 파싱된 목록 쿼리 */
export interface ParsedSearch {
  filters: ProgramFilters; // 검색 필터
  sort: ProgramSort; // 정렬 기준
  page: number; // 현재 페이지
  profile: ApplicantProfile; // 신청자 프로필
  hasProfile: boolean; // 내 조건 입력 여부
  verdicts: EligibilityVerdict[]; // 자격 판정 필터
  /** 폼에 다시 채울 값 */
  form: { // 폼 값
    sidos: Sido[]; // 시·도 필터
    sigungu: string; // 시·군·구 필터
    categoryIds: CategoryId[]; // 카테고리 필터
    tags: string[]; // 태그 필터
    statuses: ProgramStatus[]; // 상태 필터
    q: string; // 검색어
  };
}

const many = (v: string | string[] | undefined): string[] =>
  v === undefined ? [] : Array.isArray(v) ? v : v.split(",").filter(Boolean);
const one = (v: string | string[] | undefined): string => (Array.isArray(v) ? (v[0] ?? "") : (v ?? "")).trim();
const pick = <T extends string>(values: string[], allowed: readonly T[]): T[] =>
  [...new Set(values)].filter((v): v is T => (allowed as readonly string[]).includes(v));

function numberOrUndefined(value: string, min = 0, max = Number.MAX_SAFE_INTEGER): number | undefined {
  if (value === "") return undefined;
  const n = Number(value);
  return Number.isFinite(n) && n >= min && n <= max ? n : undefined;
}

const triState = (v: string): boolean | undefined => (v === "y" ? true : v === "n" ? false : undefined);

function manToWon(value: string, max: number): number | undefined {
  const n = numberOrUndefined(value, 0, max);
  return n === undefined ? undefined : Math.round(n * 10_000);
}

function integerOrUndefined(value: string, min: number, max: number): number | undefined {
  const n = numberOrUndefined(value, min, max);
  return n === undefined || !Number.isInteger(n) ? undefined : n;
}

/** URL 쿼리를 필터·프로필·페이지로 파싱 */
export function parseSearchParams(raw: RawSearchParams): ParsedSearch {
  const sidos = pick(many(raw.sido), SIDO_LIST);
  const categoryIds = pick(many(raw.category), CATEGORY_IDS);
  const tags = many(raw.tag).map((t) => t.trim()).filter(Boolean);
  const statuses = pick(many(raw.status), PROGRAM_STATUSES);
  const q = one(raw.q);
  const sigungu = one(raw.sigungu);

  const filters: ProgramFilters = {
    sidos: sidos.length ? sidos : undefined,
    sigungu: sidos.length && sigungu ? sigungu : undefined,
    categoryIds: categoryIds.length ? categoryIds : undefined,
    tags: tags.length ? tags : undefined,
    statuses: statuses.length ? statuses : undefined,
    keyword: q || undefined,
  };

  const residence = one(raw.residence);
  const profile: ApplicantProfile = {
    age: numberOrUndefined(one(raw.age), 0, 120),
    residenceSido: (SIDO_LIST as readonly string[]).includes(residence) ? (residence as Sido) : undefined,
    isHomeless: triState(one(raw.home)),
    isMarried: triState(one(raw.married)),
    isNewlywed: triState(one(raw.newlywed)),
    isStudent: triState(one(raw.student)),
    householdSize: integerOrUndefined(one(raw.household), 1, MAX_HOUSEHOLD_SIZE),
    monthlyIncomeWon: manToWon(one(raw.monthly), MAX_MONTHLY_INCOME_MAN),
    isDualIncome: triState(one(raw.dual)),
    totalAssetWon: manToWon(one(raw.asset), MAX_ASSET_MAN),
    carValueWon: manToWon(one(raw.car), MAX_ASSET_MAN),
    incomeRatioPercent: numberOrUndefined(one(raw.income), 0, 1000),
  };

  const sortRaw = one(raw.sort);
  const sort: ProgramSort = sortRaw === "latest" ? "latest" : "deadline";
  const page = Math.max(1, Math.floor(numberOrUndefined(one(raw.page), 1, 100000) ?? 1));

  return {
    filters,
    sort,
    page,
    profile,
    hasProfile: !isProfileEmpty(profile),
    verdicts: pick(many(raw.v), VERDICTS),
    form: { sidos, sigungu, categoryIds, tags, statuses, q },
  };
}

/** 쿼리 일부만 바꾼 문자열. undefined/null 은 삭제 */
export function buildQuery(raw: RawSearchParams, overrides: Record<string, string | string[] | number | null | undefined> = {}): string {
  const qs = new URLSearchParams();
  const merged: Record<string, string | string[] | number | null | undefined> = { ...raw, ...overrides };
  for (const [key, value] of Object.entries(merged)) {
    if (value === undefined || value === null || value === "") continue;
    if (Array.isArray(value)) value.forEach((v) => qs.append(key, v));
    else qs.set(key, String(value));
  }
  const s = qs.toString();
  return s ? `?${s}` : "";
}

/** 상세 링크용 '내 조건' 쿼리만 */
export function profileQuery(raw: RawSearchParams): string {
  const qs = new URLSearchParams();
  for (const key of PROFILE_KEYS) {
    const v = one(raw[key]);
    if (v) qs.set(key, v);
  }
  const s = qs.toString();
  return s ? `?${s}` : "";
}
