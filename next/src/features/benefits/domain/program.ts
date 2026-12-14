import { orderDateRange, type IsoDate } from "@/common/domain/date";
import type { CategoryId, ProgramStatus, SourceId } from "./enums";
import type { Region } from "@/common/domain/region";

/** 프로그램의 원본 출처 */
export interface ProgramSourceRef {
  source: SourceId; // 수집 소스
  externalId: string; // 원본 외부 id
  url: string | null; // 원본 안내 주소. 없으면 null
  raw: unknown; // 원본 응답
  fetchedAt: string; // 수집 시각
}

/** 청년 혜택·정책. */
export interface BenefitProgram {
  id: string; // 내부 id
  mergeKey: string; // 중복 병합 키
  title: string; // 정책 제목
  organization: string; // 운영·주관 기관
  categoryId: CategoryId; // 분류 id
  /** 검색·필터용 키워드 태그 */
  tags: string[]; // 태그
  regions: Region[]; // 지역 목록
  applicationStart: IsoDate | null; // 신청·접수 시작일
  applicationEnd: IsoDate | null; // 신청·접수 종료일
  announcementDate: IsoDate | null; // 공고일
  /** 지원 내용·자격 요약 */
  summary: string | null; // 요약
  /** 신청·상세 안내 URL */
  url: string | null; // 기관 안내 주소. 없으면 null
  sources: ProgramSourceRef[]; // 출처 목록
}

/** 수집기가 만드는 정책 초안. */
export type BenefitProgramDraft = Omit<BenefitProgram, "id" | "mergeKey">;

/** 접수 상태. 날짜가 모두 없으면 상시모집으로 보고 신청중으로 취급한다. */
/** 신청 기간으로 정책 상태를 계산한다. */
export function getProgramStatus(
  program: Pick<BenefitProgram, "applicationStart" | "applicationEnd">,
  today: IsoDate,
): ProgramStatus {
  const { start, end } = orderDateRange(program.applicationStart, program.applicationEnd);
  if (end && end < today) return "closed";
  if (start && start > today) return "upcoming";
  return "open";
}

