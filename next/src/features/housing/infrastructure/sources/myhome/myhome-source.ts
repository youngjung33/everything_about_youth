import type { NoticeSourcePort, SourceAvailability, SourceContext } from "@/features/housing/application/ports/notice-source";
import type { NoticeDraft } from "@/features/housing/domain/notice";
import { parseIsoDate } from "@/common/domain/date";
import { parseSido } from "@/common/domain/region";
import { buildUrl, normalizeServiceKey, parseDataGoKrBody } from "@/common/infrastructure/http/data-go-kr";
import { httpGetText, httpPostText, sleep } from "@/common/infrastructure/http/http";
import { findDeep, findRecords, toNumber, type Json } from "@/common/infrastructure/http/mapping";
import { parseHousingType, parseSupplyType } from "@/features/housing/domain/enums";
import { isRecruitmentTitle, parseMyhomeApplicationPeriod } from "@/features/housing/infrastructure/sources/crawlers/board-text";
import { mapMyhomeItems } from "./myhome-mapper";

const ENDPOINT = "https://apis.data.go.kr/1613000/HWSPR02/rsdtRcritNtcList";
const PUBLIC_LIST = "https://www.myhome.go.kr/hws/portal/sch/selectRsdtRcritNtcList.do";
const PUBLIC_DETAIL = "https://www.myhome.go.kr/hws/portal/sch/selectRsdtRcritNtcDetailView.do";
/** 시도 코드 (법정동 앞 2자리) */
const BRTC_CODES = ["11", "26", "27", "28", "29", "30", "31", "36", "41", "42", "43", "44", "45", "46", "47", "48", "50"];
const PAGE_SIZE = 100;
const MAX_PAGES = 20;
const PUBLIC_MAX_PAGES = 40;

/** 마이홈 소스 옵션 */
export interface MyhomeSourceOptions {
  serviceKey?: string; // 서비스 키
  getText?: (url: string) => Promise<string>; // 텍스트 조회
  postText?: (url: string, body: Record<string, string>) => Promise<string>; // 공개 목록 조회
  delayMs?: number; // 대기(ms)
}

/** 마이홈포털 공공주택 모집공고 수집 */
export class MyhomeSource implements NoticeSourcePort {
  readonly id = "myhome" as const;
  readonly label = "마이홈포털";

  constructor(private readonly options: MyhomeSourceOptions) {}

  checkAvailability(): SourceAvailability {
    return this.options.serviceKey
      ? { available: true }
      : { available: false, reason: "DATA_GO_KR_SERVICE_KEY 가 설정되지 않았습니다." };
  }

  async fetchNotices(ctx: SourceContext): Promise<NoticeDraft[]> {
    const key = normalizeServiceKey(this.options.serviceKey ?? "");
    const getText = this.options.getText ?? ((url: string) => httpGetText(url, { signal: ctx.signal }));
    const delay = this.options.delayMs ?? 250;

    // 현재 모집중 공고만 제공되는 API. 시도별로 조회한다.
    const rows: Json[] = [];
    const seen = new Set<string>();
    for (const brtcCode of BRTC_CODES) {
      let fetched = 0;
      for (let pageNo = 1; pageNo <= MAX_PAGES; pageNo++) {
        const url = buildUrl(ENDPOINT, { serviceKey: key, brtcCode, numOfRows: PAGE_SIZE, pageNo });
        const body = parseDataGoKrBody(await getText(url));
        const items = findRecords(body, "item", "items");
        for (const item of items) {
          const signature = JSON.stringify(item);
          if (seen.has(signature)) continue;
          seen.add(signature);
          rows.push(item);
        }
        fetched += items.length;
        const total = toNumber(findDeep(body, "totalCount"));
        if (items.length < PAGE_SIZE || (total !== null && fetched >= total)) break;
        await sleep(delay);
      }
      await sleep(delay);
    }
    const drafts = mapMyhomeItems(rows, { fetchedAt: ctx.fetchedAt });
    const extras = await this.fetchPublicMissing(ctx, drafts, getText, delay);
    return [...drafts, ...extras];
  }

  /** API 가 빠뜨린 공개 모집중 공고를 상세 기간과 함께 보탠다. */
  private async fetchPublicMissing(
    ctx: SourceContext,
    existing: NoticeDraft[],
    getText: (url: string) => Promise<string>,
    delay: number,
  ): Promise<NoticeDraft[]> {
    const postText =
      this.options.postText ??
      (this.options.getText
        ? null
        : (url: string, body: Record<string, string>) => httpPostText(url, body, { signal: ctx.signal }));
    if (!postText) return [];

    const seenIds = new Set(existing.flatMap((draft) => draft.sources.map((source) => source.externalId)));
    const extras: NoticeDraft[] = [];
    const today = ctx.fetchedAt.slice(0, 10);
    const begin = shiftYearMonth(today, -12);
    const end = today.replaceAll("-", "").slice(0, 6);

    for (let page = 1; page <= PUBLIC_MAX_PAGES; page++) {
      let raw: string;
      try {
        raw = await postText(PUBLIC_LIST, {
          pageIndex: String(page),
          srchbrtcCode: "",
          srchsignguCode: "",
          searchTyId: "",
          srchSuplyTy: "",
          srchHouseTy: "",
          srchSuplyPrvuseAr: "",
          srchBassMtRntchrg: "",
          srchPrgrStts: "1",
          srchPblancNm: "",
          srchRcritPblancDeYearMtBegin: begin,
          srchRcritPblancDeYearMtEnd: end,
        });
      } catch {
        break;
      }
      const parsed = parsePublicList(raw);
      if (!parsed) break;
      if (parsed.rawCount === 0) break;
      for (const row of parsed.rows) {
        if (seenIds.has(row.externalId) || !isRecruitmentTitle(row.title)) continue;
        seenIds.add(row.externalId);
        extras.push(await this.publicDraft(row, ctx, getText));
        await sleep(delay);
      }
      if (parsed.rawCount < 5) break;
    }
    return extras;
  }

  private async publicDraft(
    row: PublicMyhomeRow,
    ctx: SourceContext,
    getText: (url: string) => Promise<string>,
  ): Promise<NoticeDraft> {
    let start: string | null = null;
    let end: string | null = null;
    try {
      const html = await getText(`${PUBLIC_DETAIL}?pblancId=${row.externalId}`);
      const period = parseMyhomeApplicationPeriod(html);
      start = period.start;
      end = period.end;
    } catch {
      // 상세를 못 읽어도 목록 공고는 남긴다.
    }
    const supplyText = `${row.supplyLabel} ${row.title}`;
    let supplyType = parseSupplyType(row.supplyLabel);
    if (supplyType === "other") supplyType = parseSupplyType(row.title);
    const housing = parseHousingType(supplyText);
    const sido = parseSido(row.sidoText);
    return {
      title: row.title,
      organization: row.organization,
      supplyType,
      housingTypes: housing === "other" ? [] : [housing],
      regions: sido ? [{ sido, sigungu: null }] : [],
      applicationStart: start,
      applicationEnd: end,
      announcementDate: row.postedDate,
      winnerAnnouncementDate: null,
      totalHouseholds: null,
      eligibilityText: row.supplyLabel ? `공급유형: ${row.supplyLabel}` : null,
      url: row.url,
      complexes: [],
      sources: [
        {
          source: "myhome",
          externalId: row.externalId,
          url: row.url,
          raw: row.raw,
          fetchedAt: ctx.fetchedAt,
        },
      ],
    };
  }
}

interface PublicMyhomeRow {
  externalId: string; // 마이홈 공고 id
  title: string; // 공고 제목
  organization: string; // 공급 기관
  sidoText: string; // 시도 원문
  url: string | null; // 기관 안내 주소
  supplyLabel: string; // 공급 유형 이름
  postedDate: string | null; // 공고일
  raw: Json; // 원본 행
}

function parsePublicList(raw: string): { rows: PublicMyhomeRow[]; rawCount: number } | null {
  let decoded: unknown;
  try {
    decoded = JSON.parse(raw);
  } catch {
    return null;
  }
  if (!decoded || typeof decoded !== "object") return null;
  const list = (decoded as { resultList?: unknown }).resultList;
  if (!Array.isArray(list)) return { rows: [], rawCount: 0 };
  const rows: PublicMyhomeRow[] = [];
  for (const item of list) {
    if (!item || typeof item !== "object") continue;
    const row = item as Json;
    const id = String(row.pblancId ?? "").trim();
    const title = String(row.pblancNm ?? "").replace(/\s+/g, " ").trim();
    if (!id || !title) continue;
    const url = String(row.url ?? "").trim();
    rows.push({
      externalId: id,
      title,
      organization: String(row.suplyInsttNm ?? "").trim() || "마이홈",
      sidoText: `${row.brtcCodeNm ?? ""} ${title}`,
      url: url.startsWith("https://") ? url : `${PUBLIC_DETAIL}?pblancId=${id}`,
      supplyLabel: String(row.suplyTyNm ?? ""),
      postedDate: parseIsoDate(row.rcritPblancDe == null ? null : String(row.rcritPblancDe)),
      raw: row,
    });
  }
  return { rows, rawCount: list.length };
}

function shiftYearMonth(isoDate: string, months: number): string {
  const year = Number(isoDate.slice(0, 4));
  const month = Number(isoDate.slice(5, 7));
  const date = new Date(Date.UTC(year, month - 1 + months, 1));
  return `${date.getUTCFullYear()}${String(date.getUTCMonth() + 1).padStart(2, "0")}`;
}
