import { orderDateRange, type IsoDate } from "@/common/domain/date";
import type { HireTypeId, PostingStatus, SourceId } from "./enums";
import type { Region } from "@/common/domain/region";
import type { CareerLevel, EducationLevel } from "./conditions";

/** 프로그램의 원본 출처 */
export interface JobPostingSourceRef {
  source: SourceId; // 수집 소스
  externalId: string; // 원본 외부 id
  url: string | null; // 원본 안내 주소. 없으면 null
  raw: unknown; // 원본 응답
  fetchedAt: string; // 수집 시각
}

/** 청년·공공 일자리 공고. */
export interface JobPosting {
  id: string; // 내부 id
  mergeKey: string; // 중복 병합 키
  title: string; // 채용 제목
  organization: string; // 채용 기관
  hireTypeId: HireTypeId; // 채용 유형 id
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
  /** 고용24처럼 조건을 내려 주는 소스만 채운다 */
  careerLevel?: CareerLevel | null; // 경력 조건
  educationLevel?: EducationLevel | null; // 최소 학력
  payLabel?: string | null; // 급여 문구
  sources: JobPostingSourceRef[]; // 출처 목록
}

/** 수집기가 만드는 채용 공고 초안. */
export type JobPostingDraft = Omit<JobPosting, "id" | "mergeKey">;

/** 접수 상태. 날짜가 모두 없으면 상시모집으로 보고 신청중으로 취급한다. */
export function getJobPostingStatus(
  program: Pick<JobPosting, "applicationStart" | "applicationEnd">,
  today: IsoDate,
): PostingStatus {
  const { start, end } = orderDateRange(program.applicationStart, program.applicationEnd);
  if (end && end < today) return "closed";
  if (start && start > today) return "upcoming";
  return "open";
}

