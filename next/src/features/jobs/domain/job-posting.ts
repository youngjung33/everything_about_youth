import type { IsoDate } from "@/common/domain/date";
import type { HireTypeId, PostingStatus, SourceId } from "./enums";
import type { Region } from "@/common/domain/region";
import type { CareerLevel, EducationLevel } from "./conditions";

/** 프로그램의 원본 출처 */
export interface JobPostingSourceRef {
  source: SourceId; // source
  externalId: string; // externalId
  url: string | null; // url
  raw: unknown; // raw
  fetchedAt: string; // fetchedAt
}

/** 도메인 interface: JobPosting. */
export interface JobPosting {
  id: string; // id
  mergeKey: string; // mergeKey
  title: string; // title
  organization: string; // organization
  hireTypeId: HireTypeId; // hireTypeId
  /** 검색·필터용 키워드 태그 */
  tags: string[]; // tags
  regions: Region[]; // regions
  applicationStart: IsoDate | null; // applicationStart
  applicationEnd: IsoDate | null; // applicationEnd
  announcementDate: IsoDate | null; // announcementDate
  /** 지원 내용·자격 요약 */
  summary: string | null; // summary
  /** 신청·상세 안내 URL */
  url: string | null; // url
  /** 고용24처럼 조건을 내려 주는 소스만 채운다 */
  careerLevel?: CareerLevel | null; // 경력 조건
  educationLevel?: EducationLevel | null; // 최소 학력
  payLabel?: string | null; // 급여 문구
  sources: JobPostingSourceRef[]; // sources
}

/** 도메인 type: JobPostingDraft. */
export type JobPostingDraft = Omit<JobPosting, "id" | "mergeKey">;

/** 접수 상태. 날짜가 모두 없으면 상시모집으로 보고 신청중으로 취급한다. */
export function getJobPostingStatus(
  program: Pick<JobPosting, "applicationStart" | "applicationEnd">,
  today: IsoDate,
): PostingStatus {
  const { applicationStart: start, applicationEnd: end } = program;
  if (end && end < today) return "closed";
  if (start && start > today) return "upcoming";
  return "open";
}
