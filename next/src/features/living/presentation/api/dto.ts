import { orderDateRange, type IsoDate } from "@/common/domain/date";
import { SIDO_LIST } from "@/common/domain/region";
import { displaySummary, formatDday, stripMarkdown } from "@/common/presentation/format";
import { displayCatalogUrl } from "@/features/living/presentation/catalog-copy";
import {
  PROCEDURE_TYPE_IDS,
  PROCEDURE_TYPE_LABELS,
  GUIDE_STATUS_LABELS,
  GUIDE_STATUSES,
  SOURCE_LABELS,
} from "@/features/living/domain/enums";
import { googleCalendarDeadlineUrl } from "@/features/living/domain/calendar";
import type { ChecklistStep } from "@/features/living/domain/guide";
import type { EligibilityResult } from "@/features/living/domain/eligibility/evaluate";
import { VERDICT_LABELS } from "@/features/living/domain/eligibility/evaluate";
import { MAX_HOUSEHOLD_SIZE, STANDARDS_YEAR, URBAN_WORKER_INCOME_100 } from "@/features/living/domain/eligibility/standards";
import type { GuideListItem, SearchGuidesOutput } from "@/features/living/application/use-cases/search-guides";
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

/** 체크리스트 단계 JSON. */
export interface ChecklistStepDto {
  order: number; // 체크리스트에서 보여줄 단계 번호. 1부터
  title: string; // 단계 제목
  summary: string; // 요약
  url: string | null; // 단계 안내 주소. 없으면 null
}

/** 이사·생활 목록 한 건 JSON. */
export interface GuideSummaryDto {
  id: string; // 내부 id
  title: string; // 안내 제목
  organization: string; // 안내 기관
  procedureTypeId: string; // 절차 코드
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

/** 안내 출처 JSON. */
export interface GuideSourceDto {
  source: string; // 소스 id
  sourceLabel: string; // 소스 한글
  externalId: string; // 외부 id
  url: string | null; // 원본 안내 주소. 없으면 null
  fetchedAt: string; // 수집 시각
}

/** 이사·생활 안내 상세 JSON. */
export interface GuideDetailDto extends GuideSummaryDto {
  checklistSteps: ChecklistStepDto[]; // 체크리스트
  googleCalendarUrl: string | null; // 캘린더 URL
  sources: GuideSourceDto[]; // 수집 출처 목록
}

/** 이사·생활 목록 JSON. */
export interface GuideListDto {
  items: GuideSummaryDto[]; // 현재 페이지 항목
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

/** 이사·생활 메타 JSON. */
export interface LivingMetaDto {
  dataUpdatedAt: string | null; // 수집 시각
  procedureTypes: OptionDto[]; // 절차 유형 목록
  statuses: OptionDto[]; // 상태 필터 선택지
  verdicts: OptionDto[]; // 판정 필터 선택지
  sorts: OptionDto[]; // 정렬 선택지
  sidos: string[]; // 시·도 필터 목록
  standards: EligibilityStandardsDto; // 참고 판정 기준표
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

/** 체크리스트 DTO. */
function toChecklistStepDto(step: ChecklistStep): ChecklistStepDto {
  return {
    order: step.order,
    title: step.title,
    summary: stripMarkdown(step.summary),
    url: displayCatalogUrl(step.url),
  };
}

/** 안내 요약. */
export function toGuideSummaryDto(item: GuideListItem, today: IsoDate): GuideSummaryDto {
  const { program, status, eligibility } = item;
  const dates = orderDateRange(program.applicationStart, program.applicationEnd);
  return {
    id: program.id,
    title: program.title,
    organization: program.organization,
    procedureTypeId: program.procedureTypeId,
    categoryLabel: PROCEDURE_TYPE_LABELS[program.procedureTypeId],
    tags: program.tags,
    status,
    statusLabel: GUIDE_STATUS_LABELS[status],
    dday: formatDday(dates.start, dates.end, today),
    regions: program.regions.map((r) => ({ sido: r.sido, sigungu: r.sigungu })),
    regionLabel: regionLabel(program.regions),
    applicationStart: dates.start,
    applicationEnd: dates.end,
    announcementDate: program.announcementDate,
    summary: displaySummary(program.summary),
    url: displayCatalogUrl(program.url),
    sourceLabels: [...new Set(program.sources.map((s) => SOURCE_LABELS[s.source]))],
    eligibility: toEligibilityDto(eligibility),
  };
}

/** 안내 상세. */
export function toGuideDetailDto(item: GuideListItem, today: IsoDate): GuideDetailDto {
  const { program } = item;
  return {
    ...toGuideSummaryDto(item, today),
    checklistSteps: program.checklistSteps.map(toChecklistStepDto),
    googleCalendarUrl: googleCalendarDeadlineUrl({
      title: program.title,
      applicationEnd: orderDateRange(program.applicationStart, program.applicationEnd).end,
      summary: displaySummary(program.summary),
      url: displayCatalogUrl(program.url),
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

/** 안내 목록. */
export function toGuideListDto(result: SearchGuidesOutput, today: IsoDate): GuideListDto {
  return {
    items: result.items.map((i) => toGuideSummaryDto(i, today)),
    total: result.total,
    page: result.page,
    pageSize: result.pageSize,
    totalPages: result.totalPages,
    today,
  };
}

/** living meta. */
export function buildLivingMeta(dataUpdatedAt: string | null = null): LivingMetaDto {
  return {
    dataUpdatedAt,
    procedureTypes: PROCEDURE_TYPE_IDS.map((value) => ({ value, label: PROCEDURE_TYPE_LABELS[value] })),
    statuses: GUIDE_STATUSES.map((value) => ({ value, label: GUIDE_STATUS_LABELS[value] })),
    verdicts: (Object.keys(VERDICT_LABELS) as Array<keyof typeof VERDICT_LABELS>).map((value) => ({
      value,
      label: VERDICT_LABELS[value],
    })),
    sorts: [
      { value: "deadline", label: "마감 임박순" },
      { value: "latest", label: "최신 안내순" },
    ],
    sidos: [...SIDO_LIST],
    standards: {
      year: STANDARDS_YEAR,
      maxHouseholdSize: MAX_HOUSEHOLD_SIZE,
      urbanWorkerIncome: [...URBAN_WORKER_INCOME_100],
    },
  };
}

