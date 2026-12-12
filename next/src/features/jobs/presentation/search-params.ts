import type { ApplicantProfile } from "@/features/jobs/domain/eligibility/applicant";
import { isProfileEmpty } from "@/features/jobs/domain/eligibility/applicant";
import { MAX_HOUSEHOLD_SIZE } from "@/features/jobs/domain/eligibility/standards";
import type { EligibilityVerdict } from "@/features/jobs/domain/eligibility/evaluate";
import { CAREER_LEVELS, EDUCATION_LEVELS } from "@/features/jobs/domain/conditions";
import { HIRE_TYPE_IDS, POSTING_STATUSES, type HireTypeId, type PostingStatus } from "@/features/jobs/domain/enums";
import { SIDO_LIST, type Sido } from "@/common/domain/region";
import type { PostingSort } from "@/features/jobs/application/ports/posting-repository";
import type { PostingFilters } from "@/features/jobs/application/use-cases/search-job-postings";

/** URL 검색 파라미터 원본. */
export type RawSearchParams = Record<string, string | string[] | undefined>;

/**
 * API·앱이 보내는 '내 조건' 파라미터 키
 *  - household: 가구원수(1~8), monthly: 세대 월 소득(만원), dual: 맞벌이(y/n)
 *  - asset: 총자산(만원), car: 자동차 가액(만원, 없으면 0), account: 청약통장(y/n)
 *  - income: 도시근로자 월평균소득 대비 비율(%). household·monthly 이전 버전 호환용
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

const MAX_MONTHLY_INCOME_MAN = 100_000;
const MAX_ASSET_MAN = 10_000_000;
/** 자격 판정 필터 값. */
export const VERDICTS: EligibilityVerdict[] = ["eligible", "check", "ineligible"];

/** 목록·API 검색 파라미터를 파싱한 결과. */
export interface ParsedSearch {
  filters: PostingFilters; // 검색 필터
  sort: PostingSort; // 정렬 기준
  page: number; // 현재 페이지
  profile: ApplicantProfile; // 신청자 프로필
  hasProfile: boolean; // 내 조건 입력 여부
  verdicts: EligibilityVerdict[]; // 자격 판정 필터
  form: { // 폼 값
    sidos: Sido[]; // 시·도 필터
    sigungu: string; // 시·군·구 필터
    hireTypeIds: HireTypeId[]; // 채용 유형 목록
    tags: string[]; // 태그 필터
    statuses: PostingStatus[]; // 상태 필터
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

/** URL 쿼리를 필터·프로필·페이지 폼 값으로 파싱한다. */
export function parseSearchParams(raw: RawSearchParams): ParsedSearch {
  const sidos = pick(many(raw.sido), SIDO_LIST);
  const hireTypeIds = pick(many(raw.category), HIRE_TYPE_IDS);
  const tags = many(raw.tag).map((t) => t.trim()).filter(Boolean);
  const statuses = pick(many(raw.status), POSTING_STATUSES);
  const careerLevels = pick(many(raw.career), CAREER_LEVELS);
  const educationLevels = pick(many(raw.edu), EDUCATION_LEVELS);
  const q = one(raw.q);
  const sigungu = one(raw.sigungu);

  const filters: PostingFilters = {
    sidos: sidos.length ? sidos : undefined,
    sigungu: sidos.length && sigungu ? sigungu : undefined,
    hireTypeIds: hireTypeIds.length ? hireTypeIds : undefined,
    tags: tags.length ? tags : undefined,
    careerLevels: careerLevels.length ? careerLevels : undefined,
    educationLevels: educationLevels.length ? educationLevels : undefined,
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
  const sort: PostingSort = sortRaw === "latest" ? "latest" : "deadline";
  const page = Math.max(1, Math.floor(numberOrUndefined(one(raw.page), 1, 100000) ?? 1));

  return {
    filters,
    sort,
    page,
    profile,
    hasProfile: !isProfileEmpty(profile),
    verdicts: pick(many(raw.v), VERDICTS),
    form: { sidos, sigungu, hireTypeIds, tags, statuses, q },
  };
}

/** 기존 쿼리에서 일부 값만 바꾼 쿼리 문자열을 만든다. undefined/null 은 삭제. */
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

/** 상세 페이지 링크에 이어 붙일 '내 조건' 쿼리만 추출 */
export function profileQuery(raw: RawSearchParams): string {
  const qs = new URLSearchParams();
  for (const key of PROFILE_KEYS) {
    const v = one(raw[key]);
    if (v) qs.set(key, v);
  }
  const s = qs.toString();
  return s ? `?${s}` : "";
}
