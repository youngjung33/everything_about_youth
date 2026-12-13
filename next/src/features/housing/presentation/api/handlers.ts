import type { Clock } from "@/common/application/system";
import { todayInKst } from "@/common/domain/date";
import { ApiError } from "@/common/presentation/api/errors";
import type { ApiResult } from "@/common/presentation/api/respond";
import type { SyncRunRepository } from "@/features/housing/application/ports/sync-run-repository";
import { deadlineIcs } from "@/features/housing/domain/calendar";
import type { GetNoticeDetail } from "@/features/housing/application/use-cases/get-notice-detail";
import type { ManageSavedNotices } from "@/features/housing/application/use-cases/manage-saved-notices";
import { DEFAULT_PAGE_SIZE, type SearchNotices } from "@/features/housing/application/use-cases/search-notices";
import { parseSearchParams, type RawSearchParams } from "../search-params";
import {
  buildMeta,
  toNoticeDetailDto,
  toNoticeListDto,
  toNoticeSummaryDto,
  type HousingMetaDto,
  type NoticeDetailDto,
  type NoticeListDto,
  type NoticeSummaryDto,
} from "./dto";

/** HTTP 와 무관한 API 처리 로직. 라우트 파일은 이 결과를 Response 로 감싸기만 한다. */
export interface HousingApiDeps {
  searchNotices: SearchNotices; // 공고 검색 유스케이스
  getNoticeDetail: GetNoticeDetail; // 공고 상세 유스케이스
  manageSavedNotices: ManageSavedNotices; // 관심 공고 유스케이스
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

/**
 * GET /api/v1/housing/notices
 * 앱·API 필터(sido, status, q, v 등). 웹 공개 목록은 `page` 만 쓴다. 상태 생략 시 접수중+접수예정. pageSize 1~50.
 */
export async function handleListNotices(
  searchParams: URLSearchParams,
  deps: HousingApiDeps,
): Promise<ApiResult<NoticeListDto>> {
  const parsed = parseSearchParams(toRawSearchParams(searchParams));
  const result = await deps.searchNotices.execute({
    filters: parsed.filters,
    sort: parsed.sort,
    page: parsed.page,
    pageSize: parsePageSize(searchParams),
    profile: parsed.hasProfile ? parsed.profile : undefined,
    verdicts: parsed.hasProfile ? parsed.verdicts : undefined,
  });
  return { status: 200, body: toNoticeListDto(result, todayInKst(deps.clock.now())) };
}

/** GET /api/v1/housing/notices/:id  ('내 조건' 파라미터를 주면 자격 판정 포함) */
export async function handleGetNotice(
  id: string,
  searchParams: URLSearchParams,
  deps: HousingApiDeps,
): Promise<ApiResult<NoticeDetailDto>> {
  const parsed = parseSearchParams(toRawSearchParams(searchParams));
  const item = await deps.getNoticeDetail.execute(id, parsed.hasProfile ? parsed.profile : undefined);
  if (!item) throw new ApiError("NOTICE_NOT_FOUND");
  return { status: 200, body: toNoticeDetailDto(item, todayInKst(deps.clock.now())) };
}

/** GET /api/v1/housing/meta  (필터 선택지와 라벨) */
export async function handleGetMeta(deps: Pick<HousingApiDeps, "syncRuns">): Promise<ApiResult<HousingMetaDto>> {
  return { status: 200, body: buildMeta(await deps.syncRuns.lastSuccessAt()) };
}

/** 저장한 항목 id 목록 JSON. */
export interface SavedIdsDto {
  ids: string[]; // 식별자 목록
}

/** 저장한 항목 목록 JSON. */
export interface SavedListDto {
  items: NoticeSummaryDto[]; // 결과 목록
  total: number; // 전체 건수
  today: string; // 상태 계산 기준일
}

/** GET /api/v1/housing/saved/ids  — 목록 하트 표시용 */
export async function handleListSavedIds(userId: string, deps: Pick<HousingApiDeps, "manageSavedNotices">): Promise<ApiResult<SavedIdsDto>> {
  return { status: 200, body: { ids: await deps.manageSavedNotices.listIds(userId) } };
}

/** GET /api/v1/housing/saved  — 관심 공고 목록. '내 조건' 쿼리가 있으면 자격 판정 포함 */
export async function handleListSaved(
  userId: string,
  searchParams: URLSearchParams,
  deps: HousingApiDeps,
): Promise<ApiResult<SavedListDto>> {
  const parsed = parseSearchParams(toRawSearchParams(searchParams));
  const items = await deps.manageSavedNotices.list(userId, parsed.hasProfile ? parsed.profile : undefined);
  const today = todayInKst(deps.clock.now());
  return { status: 200, body: { items: items.map((i) => toNoticeSummaryDto(i, today)), total: items.length, today } };
}

/** PUT /api/v1/housing/saved/:id */
export async function handleSaveNotice(
  userId: string,
  noticeId: string,
  deps: Pick<HousingApiDeps, "manageSavedNotices">,
): Promise<ApiResult<{ saved: true }>> {
  const result = await deps.manageSavedNotices.save(userId, noticeId);
  if (result.status === "not_found") throw new ApiError("NOTICE_NOT_FOUND");
  if (result.status === "limit") {
    throw new ApiError("BAD_REQUEST", { message: `관심 공고는 ${result.max}개까지 저장할 수 있습니다.` });
  }
  return { status: 200, body: { saved: true } };
}

/** DELETE /api/v1/housing/saved/:id */
export async function handleUnsaveNotice(
  userId: string,
  noticeId: string,
  deps: Pick<HousingApiDeps, "manageSavedNotices">,
): Promise<ApiResult<{ saved: false }>> {
  await deps.manageSavedNotices.unsave(userId, noticeId);
  return { status: 200, body: { saved: false } };
}

/** PUT /api/v1/housing/saved  { ids: string[] }  — 비회원 기기 목록을 회원에 합친다 */
export async function handleMergeSaved(
  userId: string,
  body: { ids: string[] },
  deps: Pick<HousingApiDeps, "manageSavedNotices">,
): Promise<ApiResult<SavedIdsDto>> {
  return { status: 200, body: { ids: await deps.manageSavedNotices.merge(userId, body.ids) } };
}

/** GET /api/v1/housing/notices/:id/calendar — 접수 마감 ICS. 앱 JWT(Bearer)가 필요하다. */
export async function handleNoticeCalendar(
  id: string,
  deps: Pick<HousingApiDeps, "getNoticeDetail" | "clock">,
): Promise<Response> {
  const item = await deps.getNoticeDetail.execute(id);
  if (!item) throw new ApiError("NOTICE_NOT_FOUND");
  const ics = deadlineIcs({
    noticeId: item.notice.id,
    title: item.notice.title,
    applicationEnd: item.notice.applicationEnd,
    url: item.notice.url,
    now: deps.clock.now(),
  });
  if (!ics) throw new ApiError("BAD_REQUEST", { message: "접수 마감일이 없어 캘린더에 넣을 수 없습니다." });
  const filename = `housing-${id}.ics`;
  return new Response(ics, {
    status: 200,
    headers: {
      "Content-Type": "text/calendar; charset=utf-8",
      "Content-Disposition": `attachment; filename="${filename}"`,
      "Cache-Control": "no-store",
    },
  });
}
