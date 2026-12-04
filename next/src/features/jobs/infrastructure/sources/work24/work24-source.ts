import { httpGetText, sleep } from "@/common/infrastructure/http/http";
import { findDeep, findRecords, isRecord, str, toNumber, type Json } from "@/common/infrastructure/http/mapping";
import { parseDataGoKrBody } from "@/common/infrastructure/http/data-go-kr";
import type { JobPostingSourcePort, SourceAvailability, SourceContext } from "@/features/jobs/application/ports/posting-source";
import type { JobPostingDraft } from "@/features/jobs/domain/job-posting";
import { mapWork24Wanted, mergeWork24Detail } from "./work24-mapper";

const LIST_URL = "https://openapi.work.go.kr/opi/opi/opia/wantedApi.do";
const PAGE_SIZE = 100;
const MAX_PAGES = 3;
/** 고용24 keyword 다중검색. 쉼표로 여러 검색어를 넣으며 경력 코드는 붙이지 않는다. */
const YOUTH_PUBLIC_KEYWORD = "청년,공공,공무원,공기업";

/** 목록 조회 한 번. required 가 아니면 오류를 삼키고 빈 목록으로 둔다. */
interface Work24ListQuery {
  career?: string; // 경력 코드. N 신입
  keyword?: string; // 제목·기업 검색어
  required: boolean; // 실패 시 수집 전체를 멈출지
}

const LIST_QUERIES: Work24ListQuery[] = [
  { career: "N", required: true },
  { keyword: YOUTH_PUBLIC_KEYWORD, required: false },
];

/** 고용24(워크넷) 채용 목록 소스 옵션 */
export interface Work24SourceOptions {
  apiKey?: string; // JOBS_WORK24_API_KEY
  getText?: (url: string) => Promise<string>; // 테스트용 HTTP
  delayMs?: number; // 페이지·상세 사이 대기
}

/** 신입 목록과 청년·공공 키워드 목록을 고용24 공개 API 에서 가져오고, 상세 본문을 붙인다. 키가 없으면 수집에서 건너뛴다. */
export class Work24Source implements JobPostingSourcePort {
  readonly id = "work24" as const;
  readonly label = "고용24 채용";

  constructor(private readonly options: Work24SourceOptions = {}) {}

  checkAvailability(): SourceAvailability {
    return this.options.apiKey
      ? { available: true }
      : { available: false, reason: "JOBS_WORK24_API_KEY 가 설정되지 않았습니다." };
  }

  async fetchPostings(ctx: SourceContext): Promise<JobPostingDraft[]> {
    throwIfAborted(ctx.signal);
    const key = this.options.apiKey ?? "";
    const getText = this.options.getText ?? ((url: string) => httpGetText(url, { signal: ctx.signal }));
    const delay = this.options.delayMs ?? 300;
    const drafts: JobPostingDraft[] = [];
    const seen = new Set<string>();

    for (const query of LIST_QUERIES) {
      const rows = await this.collectQuery(query, ctx, getText, key, delay);
      for (const draft of rows) {
        const externalId = draft.sources[0]?.externalId;
        if (!externalId || seen.has(externalId)) continue;
        seen.add(externalId);
        drafts.push(draft);
      }
    }

    for (let index = 0; index < drafts.length; index++) {
      throwIfAborted(ctx.signal);
      const draft = drafts[index]!;
      const externalId = draft.sources[0]?.externalId;
      if (!externalId) continue;
      const detail = await this.fetchDetail(externalId, getText, key);
      if (detail) drafts[index] = mergeWork24Detail(draft, detail);
      if (index < drafts.length - 1) await sleep(delay);
    }

    return drafts;
  }

  private async collectQuery(
    query: Work24ListQuery,
    ctx: SourceContext,
    getText: (url: string) => Promise<string>,
    key: string,
    delay: number,
  ): Promise<JobPostingDraft[]> {
    try {
      return await this.collectPages(query, ctx, getText, key, delay);
    } catch (error) {
      if (query.required || ctx.signal?.aborted) throw error;
      return [];
    }
  }

  private async collectPages(
    query: Work24ListQuery,
    ctx: SourceContext,
    getText: (url: string) => Promise<string>,
    key: string,
    delay: number,
  ): Promise<JobPostingDraft[]> {
    const drafts: JobPostingDraft[] = [];
    const seen = new Set<string>();

    for (let page = 1; page <= MAX_PAGES; page++) {
      throwIfAborted(ctx.signal);
      const url = new URL(LIST_URL);
      url.searchParams.set("authKey", key);
      url.searchParams.set("callTp", "L");
      url.searchParams.set("returnType", "XML");
      url.searchParams.set("startPage", String(page));
      url.searchParams.set("display", String(PAGE_SIZE));
      if (query.career) url.searchParams.set("career", query.career);
      if (query.keyword) url.searchParams.set("keyword", query.keyword);

      const body = parseDataGoKrBody(await getText(url.toString())) as Json;
      const message = str(body, "message") ?? (typeof findDeep(body, "message") === "string" ? String(findDeep(body, "message")) : null);
      const rows = findRecords(body, "wanted");
      if (rows.length === 0 && message && page === 1) {
        throw new Error(message);
      }
      if (rows.length === 0) break;

      for (const row of rows) {
        const draft = mapWork24Wanted(row, ctx.fetchedAt);
        if (!draft) continue;
        const externalId = draft.sources[0]?.externalId;
        if (!externalId || seen.has(externalId)) continue;
        seen.add(externalId);
        drafts.push(draft);
      }

      const total = toNumber(findDeep(body, "total"));
      if (rows.length < PAGE_SIZE || (total !== null && drafts.length >= total)) break;
      await sleep(delay);
    }

    return drafts;
  }

  private async fetchDetail(
    wantedAuthNo: string,
    getText: (url: string) => Promise<string>,
    key: string,
  ): Promise<Json | null> {
    const url = new URL(LIST_URL);
    url.searchParams.set("authKey", key);
    url.searchParams.set("callTp", "D");
    url.searchParams.set("returnType", "XML");
    url.searchParams.set("wantedAuthNo", wantedAuthNo);
    url.searchParams.set("infoSvc", "VALIDATION");
    try {
      const body = parseDataGoKrBody(await getText(url.toString()));
      if (!isRecord(body)) return null;
      const rows = findRecords(body, "wanted", "wantedDtl", "wantedInfo");
      return rows[0] ?? (str(body, "jobCont") ? body : null);
    } catch {
      return null;
    }
  }
}

function throwIfAborted(signal?: AbortSignal): void {
  if (!signal?.aborted) return;
  const reason = signal.reason;
  throw reason instanceof Error ? reason : new Error("수집이 취소되었습니다");
}
