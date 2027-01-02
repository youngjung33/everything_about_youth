import * as cheerio from "cheerio";
import { parseIsoDate, type IsoDate } from "@/common/domain/date";
import { parseHousingType, parseSupplyType, SUPPLY_TYPE_LABELS, type HousingType, type SupplyType } from "@/features/housing/domain/enums";
import type { Complex, NoticeDraft } from "@/features/housing/domain/notice";
import { resolveSidos, type Region } from "@/common/domain/region";
import { sleep } from "@/common/infrastructure/http/http";
import type { ApplyhomeKind } from "./applyhome-mapper";

const SITE = "https://www.applyhome.co.kr/ai/aia";
const MAX_PAGES = 20;

/** 청약홈 공식 목록 종류 */
export type ApplyhomeListKind = "apt" | "remndr" | "other";

/** 청약홈 공식 목록 한 행 */
export interface ApplyhomeHtmlRow {
  list: ApplyhomeListKind; // 목록 종류
  kind: ApplyhomeKind; // 청약홈 주택군
  houseManageNo: string; // 주택관리번호
  pblancNo: string; // 공고번호
  houseSecd: string | null; // 주택구분코드
  title: string; // 주택명
  organization: string; // 시행사
  sidoText: string; // 지역 표시
  category: string; // 주택구분·공급구분
  rentOrSale: string; // 분양/임대
  announcementDate: IsoDate | null; // 모집공고일
  applicationStart: IsoDate | null; // 청약 시작일
  applicationEnd: IsoDate | null; // 청약 종료일
  winnerAnnouncementDate: IsoDate | null; // 당첨자 발표일
}

/** 공식 목록 페이지 URL */
export const APPLYHOME_LISTS: Array<{ list: ApplyhomeListKind; url: (page: number) => string }> = [
  { list: "apt", url: (page) => `${SITE}/selectAPTLttotPblancListView.do?pageIndex=${page}` },
  { list: "remndr", url: (page) => `${SITE}/selectAPTRemndrLttotPblancListView.do?pageIndex=${page}` },
  { list: "other", url: (page) => `${SITE}/selectOtherLttotPblancListView.do?pageIndex=${page}` },
];

function compact(text: string): string {
  return text.replace(/\s+/g, " ").trim();
}

function periodOf(text: string): { start: IsoDate | null; end: IsoDate | null } {
  const parts = text.split("~").map((part) => parseIsoDate(part));
  if (parts.length >= 2) return { start: parts[0] ?? null, end: parts[1] ?? null };
  const only = parseIsoDate(text);
  return { start: only, end: only };
}

function kindOf(list: ApplyhomeListKind, category: string): ApplyhomeKind {
  if (list === "apt") return "apt";
  if (list === "remndr") return /임의공급/.test(category) ? "opt" : "remndr";
  return /공공지원/.test(category) ? "pblPvtRent" : "urbty";
}

function detailUrl(row: ApplyhomeHtmlRow): string {
  const q = `houseManageNo=${encodeURIComponent(row.houseManageNo)}&pblancNo=${encodeURIComponent(row.pblancNo)}`;
  if (row.kind === "apt") return `${SITE}/selectAPTLttotPblancDetail.do?${q}`;
  if (row.kind === "remndr" || row.kind === "opt") return `${SITE}/selectAPTRemndrLttotPblancDetailView.do?${q}`;
  const secd = row.houseSecd ? `&houseSecd=${encodeURIComponent(row.houseSecd)}` : "";
  return `${SITE}/selectPRMOLttotPblancDetailView.do?${q}${secd}`;
}

function supplyOf(row: ApplyhomeHtmlRow): SupplyType {
  if (row.kind === "pblPvtRent" || /공공지원/.test(row.category)) return "public_support_rental";
  if (/국민/.test(row.category)) return "public_sale";
  if (/임대/.test(row.rentOrSale) || /민간임대/.test(row.category)) return "private_rental";
  const parsed = parseSupplyType(`${row.category} ${row.rentOrSale} ${row.title}`);
  if (parsed !== "other") return parsed;
  return "private_sale";
}

function housingOf(row: ApplyhomeHtmlRow): HousingType {
  const parsed = parseHousingType(`${row.category} ${row.title}`);
  if (parsed !== "other") return parsed;
  if (row.kind === "urbty") return "officetel";
  return "apartment";
}

/** 청약홈 공식 목록 HTML 에서 행을 읽는다. 주택관리번호가 없으면 건너뛴다. */
export function parseApplyhomeListHtml(html: string, list: ApplyhomeListKind): ApplyhomeHtmlRow[] {
  const $ = cheerio.load(html);
  const rows: ApplyhomeHtmlRow[] = [];
  $("tr[data-hmno]").each((_, tr) => {
    const houseManageNo = ($(tr).attr("data-hmno") ?? "").trim();
    const title = compact($(tr).attr("data-honm") ?? $(tr).find("td.txt_l").text());
    if (!houseManageNo || !title) return;
    const cells = $(tr)
      .find("td")
      .toArray()
      .map((td) => compact($(td).text()));
    const pblancNo = ($(tr).attr("data-pbno") ?? houseManageNo).trim() || houseManageNo;
    const houseSecd = ($(tr).attr("data-hsecd") ?? "").trim() || null;
    let sidoText = "";
    let category = "";
    let rentOrSale = "";
    let organization = "";
    let announcementDate: IsoDate | null = null;
    let applicationStart: IsoDate | null = null;
    let applicationEnd: IsoDate | null = null;
    let winnerAnnouncementDate: IsoDate | null = null;
    if (list === "apt" && cells.length >= 8) {
      sidoText = cells[0] ?? "";
      category = cells[1] ?? "";
      rentOrSale = cells[2] ?? "";
      organization = cells[4] ?? "";
      announcementDate = parseIsoDate(cells[6]);
      ({ start: applicationStart, end: applicationEnd } = periodOf(cells[7] ?? ""));
      winnerAnnouncementDate = parseIsoDate(cells[8]);
    } else if (list === "remndr" && cells.length >= 6) {
      sidoText = cells[0] ?? "";
      category = cells[1] ?? "";
      organization = cells[3] ?? "";
      announcementDate = parseIsoDate(cells[4]);
      ({ start: applicationStart, end: applicationEnd } = periodOf(cells[5] ?? ""));
      winnerAnnouncementDate = parseIsoDate(cells[6]);
    } else if (list === "other" && cells.length >= 7) {
      sidoText = cells[0] ?? "";
      category = cells[1] ?? "";
      organization = cells[3] ?? "";
      announcementDate = parseIsoDate(cells[5]);
      ({ start: applicationStart, end: applicationEnd } = periodOf(cells[6] ?? ""));
      winnerAnnouncementDate = parseIsoDate(cells[7]);
    } else {
      return;
    }
    rows.push({
      list,
      kind: kindOf(list, category),
      houseManageNo,
      pblancNo,
      houseSecd,
      title,
      organization: organization || "사업주체 미상",
      sidoText,
      category,
      rentOrSale,
      announcementDate,
      applicationStart,
      applicationEnd,
      winnerAnnouncementDate,
    });
  });
  return rows;
}

/** 공식 목록 행을 공고 초안으로 바꾼다. 접수기간이 없으면 null. */
export function mapApplyhomeHtmlRow(row: ApplyhomeHtmlRow, ctx: { fetchedAt: string }): NoticeDraft | null {
  if (!row.applicationStart || !row.applicationEnd) return null;
  const sidos = resolveSidos(row.sidoText, row.title);
  const sido = sidos.length === 1 ? sidos[0]! : null;
  const region: Region | null = sido ? { sido, sigungu: null } : null;
  const housingType = housingOf(row);
  const supplyType = supplyOf(row);
  const url = detailUrl(row);
  const complex: Complex = {
    name: row.title,
    address: null,
    region,
    housingType,
    households: null,
    units: [],
  };
  const eligibility = [
    row.category ? `주택 구분: ${row.category}` : null,
    `공급유형: ${SUPPLY_TYPE_LABELS[supplyType]}`,
    sidos.length > 0 ? `청약 지역: ${sidos.join("·")}` : null,
    `접수: ${row.applicationStart} ~ ${row.applicationEnd}`,
    `「${row.title}」 — 자격·순위·서류는 청약홈 공고문에서 확인하세요.`,
  ]
    .filter(Boolean)
    .join("\n");
  return {
    title: row.title,
    organization: row.organization,
    supplyType,
    housingTypes: housingType === "other" ? [] : [housingType],
    regions: sidos.map((s) => ({ sido: s, sigungu: null })),
    applicationStart: row.applicationStart,
    applicationEnd: row.applicationEnd,
    announcementDate: row.announcementDate,
    winnerAnnouncementDate: row.winnerAnnouncementDate,
    totalHouseholds: null,
    eligibilityText: eligibility,
    url,
    complexes: [complex],
    sources: [
      {
        source: "applyhome",
        externalId: `${row.kind}:${row.houseManageNo}:${row.pblancNo}`,
        url,
        raw: row,
        fetchedAt: ctx.fetchedAt,
      },
    ],
  };
}

/** 공식 목록을 lookback 기간만큼 읽어 API 가 빠진 공고를 보강한다. */
export async function fetchApplyhomeHtmlDrafts(input: {
  getHtml: (url: string) => Promise<string>; // 목록 HTML 조회
  sinceIso: IsoDate; // 모집공고일 하한
  fetchedAt: string; // 수집 시각
  delayMs?: number; // 요청 간격
  onWarn?: (message: string) => void; // 경고
}): Promise<NoticeDraft[]> {
  const drafts: NoticeDraft[] = [];
  const seen = new Set<string>();
  for (const list of APPLYHOME_LISTS) {
    for (let page = 1; page <= MAX_PAGES; page++) {
      let html: string;
      try {
        html = await input.getHtml(list.url(page));
      } catch (e) {
        input.onWarn?.(`[applyhome] 공식 목록 조회 실패 ${list.list} ${page}: ${e instanceof Error ? e.message : String(e)}`);
        break;
      }
      const rows = parseApplyhomeListHtml(html, list.list);
      if (rows.length === 0) break;
      let reachedCutoff = false;
      for (const row of rows) {
        if (row.announcementDate && row.announcementDate < input.sinceIso) {
          reachedCutoff = true;
          continue;
        }
        const draft = mapApplyhomeHtmlRow(row, { fetchedAt: input.fetchedAt });
        if (!draft) continue;
        const id = draft.sources[0]!.externalId;
        if (seen.has(id)) continue;
        seen.add(id);
        drafts.push(draft);
      }
      const last = rows[rows.length - 1];
      if (reachedCutoff || (last?.announcementDate && last.announcementDate < input.sinceIso)) break;
      if (input.delayMs) await sleep(input.delayMs);
    }
  }
  return drafts;
}
