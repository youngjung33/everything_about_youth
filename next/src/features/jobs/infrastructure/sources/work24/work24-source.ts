import { httpGetText, sleep } from "@/common/infrastructure/http/http";
import { findDeep, findRecords, str, toNumber, type Json } from "@/common/infrastructure/http/mapping";
import { parseDataGoKrBody } from "@/common/infrastructure/http/data-go-kr";
import type { JobPostingSourcePort, SourceAvailability, SourceContext } from "@/features/jobs/application/ports/posting-source";
import type { JobPostingDraft } from "@/features/jobs/domain/job-posting";
import { mapWork24Wanted } from "./work24-mapper";

const LIST_URL = "https://openapi.work.go.kr/opi/opi/opia/wantedApi.do";
const PAGE_SIZE = 100;
const MAX_PAGES = 3;

/** 고용24(워크넷) 채용 목록 소스 옵션 */
export interface Work24SourceOptions {
  apiKey?: string; // JOBS_WORK24_API_KEY
  getText?: (url: string) => Promise<string>; // 테스트용 HTTP
  delayMs?: number; // 페이지 사이 대기
}

/** 신입 채용을 고용24 공개 API 에서 가져온다. 키가 없으면 수집에서 건너뛴다. */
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
    const key = this.options.apiKey ?? "";
    const getText = this.options.getText ?? ((url: string) => httpGetText(url, { signal: ctx.signal }));
    const delay = this.options.delayMs ?? 300;
    const drafts: JobPostingDraft[] = [];
    const seen = new Set<string>();

    for (let page = 1; page <= MAX_PAGES; page++) {
      const url = new URL(LIST_URL);
      url.searchParams.set("authKey", key);
      url.searchParams.set("callTp", "L");
      url.searchParams.set("returnType", "XML");
      url.searchParams.set("startPage", String(page));
      url.searchParams.set("display", String(PAGE_SIZE));
      url.searchParams.set("career", "N");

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
}
