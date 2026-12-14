import { orderDateRange, type IsoDate } from "@/common/domain/date";
import { SIDO_LIST } from "@/common/domain/region";
import { displaySummary, formatDday } from "@/common/presentation/format";
import type { EligibilityResult } from "@/features/finance/domain/eligibility/evaluate";
import { VERDICT_LABELS } from "@/features/finance/domain/eligibility/evaluate";
import { MAX_HOUSEHOLD_SIZE, STANDARDS_YEAR, URBAN_WORKER_INCOME_100 } from "@/features/finance/domain/eligibility/standards";
import {
  PRODUCT_TYPE_IDS,
  PRODUCT_TYPE_LABELS,
  SCHEME_STATUS_LABELS,
  SCHEME_STATUSES,
  SOURCE_LABELS,
} from "@/features/finance/domain/enums";
import { googleCalendarDeadlineUrl } from "@/features/finance/domain/calendar";
import type { SchemeListItem, SearchSchemesOutput } from "@/features/finance/application/use-cases/search-schemes";
import { regionLabel } from "../region-label";

/**
 * 모바일/웹 앱(Flutter)이 소비하는 JSON 계약.
 * 값(코드)과 한글 라벨을 함께 내려 클라이언트가 라벨 표를 복제하지 않아도 되게 한다.
 * 금액은 원, 면적은 ㎡, 날짜는 YYYY-MM-DD(KST 기준) 이다.
 */
/** 내 조건 판정 JSON. */
export interface EligibilityDto {
  verdict: string; // 판정 코드
  verdictLabel: string; // 판정 한글 라벨
  reasons: string[]; // 판정 사유
  notes: string[]; // 추가 안내
}

/** 지역 JSON. */
export interface RegionDto {
  sido: string; // 시·도
  sigungu: string | null; // 시·군·구
}

/** 주거·자금 목록 한 건 JSON. */
export interface SchemeSummaryDto {
  id: string; // 내부 id
  title: string; // 제도 제목
  organization: string; // 운영·주관 기관
  productTypeId: string; // 제도 유형
  categoryLabel: string; // 유형 한글
  tags: string[]; // 태그
  status: string; // 상태 코드
  statusLabel: string; // 상태 한글
  dday: string | null; // 마감·시작까지 남은 날 표시
  regions: RegionDto[]; // 지역 목록
  regionLabel: string; // 지역 요약
  applicationStart: string | null; // 접수 시작
  applicationEnd: string | null; // 접수 종료
  announcementDate: string | null; // 공고일
  summary: string | null; // 요약
  url: string | null; // 기관 안내 주소. 없으면 null
  sourceLabels: string[]; // 출처 라벨
  eligibility: EligibilityDto | null; // 참고 판정
}

/** 출처 JSON. */
export interface ProgramSourceDto {
  source: string; // 소스 id
  sourceLabel: string; // 소스 한글
  externalId: string; // 외부 id
  url: string | null; // 원본 안내 주소. 없으면 null
  fetchedAt: string; // 수집 시각
}

/** 주거·자금 상세 JSON. */
export interface SchemeDetailDto extends SchemeSummaryDto {
  googleCalendarUrl: string | null; // 캘린더 URL
  sources: ProgramSourceDto[]; // 수집 출처 목록
}

/** 주거·자금 목록 JSON. */
export interface SchemeListDto {
  items: SchemeSummaryDto[]; // 현재 페이지 항목
  total: number; // 필터 적용 후 전체 건수
  page: number; // 현재 페이지(1부터)
  pageSize: number; // 페이지 크기
  totalPages: number; // 전체 페이지 수
  today: string; // 상태 계산 기준일(KST)
}

/** 필터 선택지 JSON. */
export interface OptionDto {
  value: string; // 선택지 코드
  label: string; // 선택지 한글
}

/** 자격 판정에 쓰는 기준표(참고용). 앱이 입력 화면에서 소득 수준을 안내할 때 쓴다. */
export interface EligibilityStandardsDto {
  year: number; // 기준 연도
  maxHouseholdSize: number; // 가구원 상한
  urbanWorkerIncome: number[]; // 월소득 표
}

/** 주거·자금 메타 JSON. */
export interface FinanceMetaDto {
  dataUpdatedAt: string | null; // 수집 시각
  categories: OptionDto[]; // 채용 유형 목록
  statuses: OptionDto[]; // 상태 필터 선택지
  verdicts: OptionDto[]; // 판정 필터 선택지
  sorts: OptionDto[]; // 정렬 선택지
  sidos: string[]; // 시·도 필터 목록
  standards: EligibilityStandardsDto; // 자격 판정 기준표
}

/** 판정 DTO 변환. */
function toEligibilityDto(result: EligibilityResult | null): EligibilityDto | null {
  if (!result) return null;
  return {
    verdict: result.verdict,
    verdictLabel: VERDICT_LABELS[result.verdict],
    reasons: result.reasons,
    notes: result.notes,
  };
}

/** 제도 요약. */
export function toSchemeSummaryDto(item: SchemeListItem, today: IsoDate): SchemeSummaryDto {
  const { program, status, eligibility } = item;
  const dates = orderDateRange(program.applicationStart, program.applicationEnd);
  return {
    id: program.id,
    title: program.title,
    organization: program.organization,
    productTypeId: program.productTypeId,
    categoryLabel: PRODUCT_TYPE_LABELS[program.productTypeId],
    tags: program.tags,
    status,
    statusLabel: SCHEME_STATUS_LABELS[status],
    dday: formatDday(dates.start, dates.end, today),
    regions: program.regions.map((r) => ({ sido: r.sido, sigungu: r.sigungu })),
    regionLabel: regionLabel(program.regions),
    applicationStart: dates.start,
    applicationEnd: dates.end,
    announcementDate: program.announcementDate,
    summary: displaySummary(program.summary),
    url: program.url,
    sourceLabels: [...new Set(program.sources.map((s) => SOURCE_LABELS[s.source]))],
    eligibility: toEligibilityDto(eligibility),
  };
}

/** 제도 상세. */
export function toSchemeDetailDto(item: SchemeListItem, today: IsoDate): SchemeDetailDto {
  const { program } = item;
  return {
    ...toSchemeSummaryDto(item, today),
    googleCalendarUrl: googleCalendarDeadlineUrl({
      title: program.title,
      applicationEnd: orderDateRange(program.applicationStart, program.applicationEnd).end,
      summary: displaySummary(program.summary),
      url: program.url,
    }),
    sources: program.sources.map((s) => ({
      source: s.source,
      sourceLabel: SOURCE_LABELS[s.source],
      externalId: s.externalId,
      url: s.url,
      fetchedAt: s.fetchedAt,
    })),
  };
}

/** 제도 목록. */
export function toSchemeListDto(result: SearchSchemesOutput, today: IsoDate): SchemeListDto {
  return {
    items: result.items.map((i) => toSchemeSummaryDto(i, today)),
    total: result.total,
    page: result.page,
    pageSize: result.pageSize,
    totalPages: result.totalPages,
    today,
  };
}

/** finance meta. */
export function buildFinanceMeta(dataUpdatedAt: string | null = null): FinanceMetaDto {
  return {
    dataUpdatedAt,
    categories: PRODUCT_TYPE_IDS.map((value) => ({ value, label: PRODUCT_TYPE_LABELS[value] })),
    statuses: SCHEME_STATUSES.map((value) => ({ value, label: SCHEME_STATUS_LABELS[value] })),
    verdicts: (Object.keys(VERDICT_LABELS) as Array<keyof typeof VERDICT_LABELS>).map((value) => ({
      value,
      label: VERDICT_LABELS[value],
    })),
    sorts: [
      { value: "deadline", label: "마감 임박순" },
      { value: "latest", label: "최신 제도순" },
    ],
    sidos: [...SIDO_LIST],
    standards: {
      year: STANDARDS_YEAR,
      maxHouseholdSize: MAX_HOUSEHOLD_SIZE,
      urbanWorkerIncome: [...URBAN_WORKER_INCOME_100],
    },
  };
}

