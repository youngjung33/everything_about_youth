import type { Clock } from "@/common/application/system";
import { todayInKst } from "@/common/domain/date";
import { ApiError } from "@/common/presentation/api/errors";
import type { ApiResult } from "@/common/presentation/api/respond";
import type { SyncRunRepository } from "@/features/jobs/application/ports/sync-run-repository";
import { deadlineIcs } from "@/features/jobs/domain/calendar";
import type { GetJobPostingDetail } from "@/features/jobs/application/use-cases/get-job-posting-detail";
import type { ManageSavedPostings } from "@/features/jobs/application/use-cases/manage-saved-postings";
import { DEFAULT_PAGE_SIZE, type SearchJobPostings } from "@/features/jobs/application/use-cases/search-job-postings";
import type { PostingListItem } from "@/features/jobs/application/use-cases/search-job-postings";
import { parseSearchParams, type RawSearchParams } from "../search-params";
import {
  buildJobsMeta,
  toPostingDetailDto,
  toPostingListDto,
  toPostingSummaryDto,
  type JobsMetaDto,
  type PostingDetailDto,
  type PostingListDto,
  type PostingSummaryDto,
} from "./dto";

/** 일자리 API 핸들러가 쓰는 의존성. */
export interface JobsApiDeps {
  searchPostings: SearchJobPostings; // 채용 검색 유스케이스
  getJobPostingDetail: GetJobPostingDetail; // 채용 상세 유스케이스
  manageSavedPostings: ManageSavedPostings; // 관심 채용 유스케이스
  syncRuns: Pick<SyncRunRepository, "lastSuccessAt">; // 수집 실행 저장소
  clock: Clock; // 시계
}

/** 목록 API pageSize 상한 */
export const MAX_API_PAGE_SIZE = 50;

/** 반복 쿼리 키를 배열로 유지해 API 검색 파서에 넘긴다. 웹 공개 목록은 `page` 만 쓴다. */
export function toRawSearchParams(searchParams: URLSearchParams): RawSearchParams {
  const raw: Record<string, string | string[]> = {};
  for (const key of new Set(searchParams.keys())) {
    const values = searchParams.getAll(key);
    raw[key] = values.length === 1 ? values[0]! : values;
  }
  return raw;
}

function parsePageSize(searchParams: URLSearchParams): number {
  const n = Number(searchParams.get("pageSize"));
  if (!Number.isFinite(n) || n < 1) return DEFAULT_PAGE_SIZE;
  return Math.min(MAX_API_PAGE_SIZE, Math.floor(n));
}

/** GET /api/v1/jobs/postings — 앱·API 목록. 웹 공개 목록은 `page` 만 쓴다. '내 조건' 쿼리가 있으면 자격 판정 포함 */
export async function handleListPostings(
  searchParams: URLSearchParams,
  deps: JobsApiDeps,
): Promise<ApiResult<PostingListDto>> {
  const parsed = parseSearchParams(toRawSearchParams(searchParams));
  const result = await deps.searchPostings.execute({
    filters: parsed.filters,
    sort: parsed.sort,
    page: parsed.page,
    pageSize: parsePageSize(searchParams),
    profile: parsed.hasProfile ? parsed.profile : undefined,
    verdicts: parsed.hasProfile ? parsed.verdicts : undefined,
  });
  return { status: 200, body: toPostingListDto(result, todayInKst(deps.clock.now())) };
}

/** GET /api/v1/jobs/postings/:id — 채용 상세. '내 조건' 쿼리가 있으면 자격 판정 포함 */
export async function handleGetPosting(
  id: string,
  searchParams: URLSearchParams,
  deps: JobsApiDeps,
): Promise<ApiResult<PostingDetailDto>> {
  const parsed = parseSearchParams(toRawSearchParams(searchParams));
  const item = await deps.getJobPostingDetail.execute(id, parsed.hasProfile ? parsed.profile : undefined);
  if (!item) throw new ApiError("POSTING_NOT_FOUND");
  return { status: 200, body: toPostingDetailDto(item, todayInKst(deps.clock.now())) };
}

/** GET /api/v1/jobs/meta  (필터 선택지와 라벨) */
export async function handleGetMeta(deps: Pick<JobsApiDeps, "syncRuns">): Promise<ApiResult<JobsMetaDto>> {
  return { status: 200, body: buildJobsMeta(await deps.syncRuns.lastSuccessAt()) };
}

/** 저장한 항목 id 목록 JSON. */
export interface SavedIdsDto {
  ids: string[]; // 식별자 목록
}

/** 저장한 항목 목록 JSON. */
export interface SavedListDto {
  items: PostingSummaryDto[]; // 결과 목록
  total: number; // 전체 건수
  today: string; // 상태 계산 기준일
}

/** GET /api/v1/jobs/saved/ids  — 목록 하트 표시용 */
export async function handleListSavedIds(userId: string, deps: Pick<JobsApiDeps, "manageSavedPostings">): Promise<ApiResult<SavedIdsDto>> {
  return { status: 200, body: { ids: await deps.manageSavedPostings.listIds(userId) } };
}

/** GET /api/v1/jobs/saved  — 관심 채용 공고 목록. '내 조건' 쿼리가 있으면 자격 판정 포함 */
export async function handleListSaved(
  userId: string,
  searchParams: URLSearchParams,
  deps: JobsApiDeps,
): Promise<ApiResult<SavedListDto>> {
  const parsed = parseSearchParams(toRawSearchParams(searchParams));
  const items = await deps.manageSavedPostings.list(userId, parsed.hasProfile ? parsed.profile : undefined);
  const today = todayInKst(deps.clock.now());
  return {
    status: 200,
    body: { items: items.map((i: PostingListItem) => toPostingSummaryDto(i, today)), total: items.length, today },
  };
}

/** PUT /api/v1/jobs/saved/:id — 관심 채용 저장 */
export async function handleSavePosting(
  userId: string,
  postingId: string,
  deps: Pick<JobsApiDeps, "manageSavedPostings">,
): Promise<ApiResult<{ saved: true }>> {
  const result = await deps.manageSavedPostings.save(userId, postingId);
  if (result.status === "not_found") throw new ApiError("POSTING_NOT_FOUND");
  if (result.status === "limit") {
    throw new ApiError("BAD_REQUEST", { message: `관심 공고는 ${result.max}개까지 저장할 수 있습니다.` });
  }
  return { status: 200, body: { saved: true } };
}

/** DELETE /api/v1/jobs/saved/:id — 관심 채용 해제 */
export async function handleUnsavePosting(
  userId: string,
  postingId: string,
  deps: Pick<JobsApiDeps, "manageSavedPostings">,
): Promise<ApiResult<{ saved: false }>> {
  await deps.manageSavedPostings.unsave(userId, postingId);
  return { status: 200, body: { saved: false } };
}

/** PUT /api/v1/jobs/saved  { ids: string[] }  — 비회원 기기 목록을 회원에 합친다 */
export async function handleMergeSaved(
  userId: string,
  body: { ids: string[] },
  deps: Pick<JobsApiDeps, "manageSavedPostings">,
): Promise<ApiResult<SavedIdsDto>> {
  return { status: 200, body: { ids: await deps.manageSavedPostings.merge(userId, body.ids) } };
}

/** GET /api/v1/jobs/postings/:id/calendar — 마감 ICS. 앱 JWT(Bearer)가 필요하다. */
export async function handlePostingCalendar(
  id: string,
  deps: Pick<JobsApiDeps, "getJobPostingDetail" | "clock">,
): Promise<Response> {
  const item = await deps.getJobPostingDetail.execute(id);
  if (!item) throw new ApiError("POSTING_NOT_FOUND");
  const ics = deadlineIcs({
    postingId: item.program.id,
    title: item.program.title,
    applicationEnd: item.program.applicationEnd,
    url: item.program.url,
    now: deps.clock.now(),
  });
  if (!ics) throw new ApiError("BAD_REQUEST", { message: "신청 마감일이 없어 캘린더에 넣을 수 없습니다." });
  const filename = `jobs-${id}.ics`;
  return new Response(ics, {
    status: 200,
    headers: {
      "Content-Type": "text/calendar; charset=utf-8",
      "Content-Disposition": `attachment; filename="${filename}"`,
      "Cache-Control": "no-store",
    },
  });
}
