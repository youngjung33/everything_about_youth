import type { NoticeSourcePort, SourceAvailability, SourceContext } from "@/features/housing/application/ports/notice-source";
import type { NoticeDraft } from "@/features/housing/domain/notice";
import { parseIsoDate } from "@/common/domain/date";
import { parseSido, resolveSidos } from "@/common/domain/region";
import { buildUrl, normalizeServiceKey, parseDataGoKrBody } from "@/common/infrastructure/http/data-go-kr";
import { httpGetText, httpPostText, sleep } from "@/common/infrastructure/http/http";
import { findDeep, findRecords, str, toNumber, type Json } from "@/common/infrastructure/http/mapping";
import { parseHousingType, resolveSupplyType } from "@/features/housing/domain/enums";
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
  onWarn?: (message: string) => void; // 공개 목록 조회 실패 알림
}

/** 마이홈포털 공공주택 모집공고 수집 */
export class MyhomeSource implements NoticeSourcePort {
  readonly id = "myhome" as const;
  readonly label = "마이홈포털";

  private listed: string[] | null = null; // 직전 수집에서 빠짐없이 읽은 게시 중 id

  constructor(private readonly options: MyhomeSourceOptions) {}

  listedExternalIds(): readonly string[] | null {
    return this.listed;
  }

  checkAvailability(): SourceAvailability {
    return this.options.serviceKey
      ? { available: true }
      : { available: false, reason: "DATA_GO_KR_SERVICE_KEY 가 설정되지 않았습니다." };
  }

  async fetchNotices(ctx: SourceContext): Promise<NoticeDraft[]> {
    this.listed = null;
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

    const warn = (page: number, reason: string) =>
      this.options.onWarn?.(`[myhome] 공개 목록 ${page}쪽 조회 실패: ${reason}. 사라진 공고를 마감하지 않습니다.`);
    const listedIds = new Set<string>();
    let complete = false;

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
      } catch (error) {
        warn(page, error instanceof Error ? error.message : String(error));
        break;
      }
      const parsed = parsePublicList(raw);
      if (!parsed) {
        warn(page, "응답 형식 오류");
        break;
      }
      const before = listedIds.size;
      for (const row of parsed.rows) listedIds.add(row.externalId);
      for (const row of parsed.rows) {
        if (seenIds.has(row.externalId) || !isRecruitmentTitle(row.title)) continue;
        seenIds.add(row.externalId);
        extras.push(await this.publicDraft(row, ctx, getText));
        await sleep(delay);
      }
      const reachedTotal = parsed.total !== null && listedIds.size >= parsed.total;
      if (reachedTotal || parsed.rawCount < 5) {
        complete = parsed.total === null || reachedTotal;
        if (!complete) warn(page, `전체 ${parsed.total}건 중 ${listedIds.size}건만 읽음`);
        break;
      }
      if (listedIds.size === before) {
        warn(page, "같은 목록이 반복됨");
        break;
      }
      if (page === PUBLIC_MAX_PAGES) warn(page, "최대 쪽수 초과");
    }
    // 빈 목록은 일시 장애일 수 있어 완결로 보지 않는다.
    if (complete && listedIds.size > 0) this.listed = [...new Set([...seenIds, ...listedIds])];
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
    const supplyType = resolveSupplyType(row.supplyLabel, row.title);
    const housing = parseHousingType(supplyText);
    const resolved = resolveSidos(row.regionText, row.title);
    const fallback = resolved.length === 0 ? parseSido(row.sidoText) : null;
    const sidos = fallback ? [fallback] : resolved;
    return {
      title: row.title,
      organization: row.organization,
      supplyType,
      housingTypes: housing === "other" ? [] : [housing],
      regions: sidos.map((sido) => ({ sido, sigungu: null })),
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
  sidoText: string; // 시도 원문과 제목
  regionText: string; // 시도 원문
  url: string | null; // 기관 안내 주소
  supplyLabel: string; // 공급 유형 이름
  postedDate: string | null; // 공고일
  raw: Json; // 원본 행
}

function parsePublicList(raw: string): { rows: PublicMyhomeRow[]; rawCount: number; total: number | null } | null {
  let decoded: unknown;
  try {
    decoded = JSON.parse(raw);
  } catch {
    return null;
  }
  if (!decoded || typeof decoded !== "object") return null;
  const list = (decoded as { resultList?: unknown }).resultList;
  if (!Array.isArray(list)) return null;
  const total = toNumber((decoded as { resultCnt?: unknown }).resultCnt);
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
      regionText: str(row, "brtcCodeNm", "mhshldBrtcCodeNm", "lfstsAreaBrtcCodeNm") ?? "",
      url: url.startsWith("https://") ? url : `${PUBLIC_DETAIL}?pblancId=${id}`,
      supplyLabel: String(row.suplyTyNm ?? ""),
      postedDate: parseIsoDate(row.rcritPblancDe == null ? null : String(row.rcritPblancDe)),
      raw: row,
    });
  }
  return { rows, rawCount: list.length, total };
}

function shiftYearMonth(isoDate: string, months: number): string {
  const year = Number(isoDate.slice(0, 4));
  const month = Number(isoDate.slice(5, 7));
  const date = new Date(Date.UTC(year, month - 1 + months, 1));
  return `${date.getUTCFullYear()}${String(date.getUTCMonth() + 1).padStart(2, "0")}`;
}
