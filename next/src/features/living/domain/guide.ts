import { orderDateRange, type IsoDate } from "@/common/domain/date";
import type { ProcedureTypeId, GuideStatus } from "./enums";
import type { Region } from "@/common/domain/region";

/** 안내 체크리스트 한 단계. */
export interface ChecklistStep {
  order: number; // 체크리스트 순서(1부터)
  title: string; // 단계 제목
  summary: string; // 요약
  url: string | null; // 단계 안내 주소. 없으면 null
}

/** 안내의 원본 출처 */
export interface GuideSourceRef {
  source: import("./enums").SourceId; // 수집 소스
  externalId: string; // 원본 외부 id
  url: string | null; // 원본 안내 주소. 없으면 null
  raw: unknown; // 원본 응답
  fetchedAt: string; // 수집 시각
}

/** 이사·생활 안내. */
export interface LivingGuide {
  id: string; // 내부 id
  mergeKey: string; // 중복 병합 키
  title: string; // 안내 제목
  organization: string; // 안내 기관
  procedureTypeId: ProcedureTypeId; // 절차 유형 id
  tags: string[]; // 태그
  regions: Region[]; // 지역 목록
  applicationStart: IsoDate | null; // 신청·접수 시작일
  applicationEnd: IsoDate | null; // 신청·접수 종료일
  announcementDate: IsoDate | null; // 공고일
  summary: string | null; // 요약
  checklistSteps: ChecklistStep[]; // 체크리스트 단계
  url: string | null; // 기관 안내 주소. 없으면 null
  sources: GuideSourceRef[]; // 출처 목록
}

/** 수집기가 만드는 안내 초안. */
export type LivingGuideDraft = Omit<LivingGuide, "id" | "mergeKey">;

/** 접수·진행 상태. 날짜가 없으면 진행중(open)으로 본다. */
export function getGuideStatus(
  program: Pick<LivingGuide, "applicationStart" | "applicationEnd">,
  today: IsoDate,
): GuideStatus {
  const { start, end } = orderDateRange(program.applicationStart, program.applicationEnd);
  if (end && end < today) return "closed";
  if (start && start > today) return "upcoming";
  return "open";
}

