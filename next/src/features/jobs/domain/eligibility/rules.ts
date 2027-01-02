import type { HireTypeId } from "../enums";
import { JOB_YOUTH_MIN_AGE, JOB_YOUTH_MAX_AGE, YOUTH_MAX_AGE, YOUTH_MIN_AGE } from "./standards";

/** 채용 유형별 자격 규칙. */
export interface HireTypeRule {
  minAge?: number; // 최소 나이
  maxAge?: number; // 최대 나이
  softMinAge?: number; // 이 나이부터 minAge 미만까지는 확인 필요
  softMaxAge?: number; // maxAge 초과부터 이 나이까지는 확인 필요
  softOutside?: boolean; // 연령 범위 밖이면 항상 확인 필요
  softAgeReason?: string; // 경계 연령 안내
  requiresYouth?: boolean; // 청년 필수 여부
  requiresResidenceMatch?: boolean; // 거주 지역 일치 필요 여부
  needsReview?: string; // 다른 조건을 충족해도 확인이 필요한 사유
  alwaysCheck?: string; // 항상 확인할 안내
}

const NO_AGE_LIMIT = "공통 연령 제한이 없어 지원 자격은 공고별로 확인이 필요합니다";
const EDGE_AGE = "공고마다 연령 기준과 병역 기간 연장이 다름";

/** 공고 유형별 참고용 자격 기준 */
export const HIRE_TYPE_RULES: Record<HireTypeId, HireTypeRule> = {
  public_official: {
    minAge: 18,
    alwaysCheck: "공무원 시험은 직급·가산점·응시자격(학력·연령)을 매 공고별로 확인해야 합니다.",
  },
  public_corp: {
    needsReview: NO_AGE_LIMIT,
    alwaysCheck: "공기업 채용은 NCS·학력·가점·전형 일정을 기관 공고에서 확인하세요.",
  },
  youth: {
    minAge: YOUTH_MIN_AGE,
    maxAge: YOUTH_MAX_AGE,
    softMinAge: JOB_YOUTH_MIN_AGE,
    softMaxAge: 49,
    softAgeReason: EDGE_AGE,
    alwaysCheck: "청년 전용 채용은 연령·거주지·학력 요건이 공고마다 다릅니다.",
  },
  new_grad: {
    needsReview: NO_AGE_LIMIT,
    alwaysCheck: "신입 채용은 졸업 시기·경력 제한(신입 지원 가능 여부)을 공고 본문에서 확인하세요.",
  },
  intern: {
    minAge: JOB_YOUTH_MIN_AGE,
    maxAge: JOB_YOUTH_MAX_AGE,
    softOutside: true,
    softAgeReason: "인턴 연령 제한 여부는 공고마다 다름",
    alwaysCheck: "인턴·체험은 기간·시간·지원금·재학·졸업 요건이 다릅니다.",
  },
  other: {
    alwaysCheck: "채용 유형을 특정할 수 없어 기관 공식 공고 확인이 필요합니다.",
  },
};

const YOUTH_PROGRAM = { minAge: YOUTH_MIN_AGE, maxAge: JOB_YOUTH_MAX_AGE, softMinAge: JOB_YOUTH_MIN_AGE, softAgeReason: EDGE_AGE };

/** 큐레이션 항목별 자격 규칙. 키는 curated slug. 없는 항목은 유형 규칙을 따른다. */
export const CURATED_HIRE_RULES: Record<string, HireTypeRule> = {
  "work24-job-list": {
    needsReview: NO_AGE_LIMIT,
    alwaysCheck: "고용24 채용정보는 민간·공공 공고를 모은 검색 서비스입니다.",
  },
  "work24-youth": {
    ...YOUTH_PROGRAM,
    softMaxAge: YOUTH_MAX_AGE,
    needsReview: "참여 요건은 프로그램·공고별로 확인이 필요합니다",
    alwaysCheck: HIRE_TYPE_RULES.youth.alwaysCheck,
  },
  "youth-intern-portal": {
    ...YOUTH_PROGRAM,
    softMaxAge: YOUTH_MAX_AGE,
    needsReview: "재학·졸업 여부와 모집 기간은 프로그램별로 확인이 필요합니다",
    alwaysCheck: HIRE_TYPE_RULES.intern.alwaysCheck,
  },
  "local-youth-employ": {
    ...YOUTH_PROGRAM,
    softMaxAge: 49,
    needsReview: "거주지 요건과 모집 기간은 지자체 공고에서 확인이 필요합니다",
    alwaysCheck: HIRE_TYPE_RULES.youth.alwaysCheck,
  },
};

/** curated 출처의 slug 로 항목별 규칙을 찾는다. 없으면 undefined. */
export function curatedRuleFor(item: {
  mergeKey?: string;
  sources?: readonly { source: string; externalId: string }[];
}): HireTypeRule | undefined {
  const slug =
    item.sources?.find((s) => s.source === "curated")?.externalId ??
    (item.mergeKey?.startsWith("curated:") ? item.mergeKey.slice("curated:".length) : undefined);
  return slug !== undefined && Object.hasOwn(CURATED_HIRE_RULES, slug) ? CURATED_HIRE_RULES[slug] : undefined;
}

export { YOUTH_MIN_AGE, YOUTH_MAX_AGE };
