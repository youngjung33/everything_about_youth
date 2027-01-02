import * as cheerio from "cheerio";
import { parseIsoDate } from "@/common/domain/date";
import { isYouthOnlyTitle, type SupplyType } from "@/features/housing/domain/enums";
import type { BoardDetail, BoardRow, BoardStrategy } from "../board-crawler";
import { parseGhAttachments } from "../board-attachments";
import { htmlToPlain } from "../board-text";

const APPLY = "https://apply.gh.or.kr";

/** 게시판은 'YY.MM.DD' 형식으로 등록일을 보여준다. */
export function parseGhDate(text: string): string | null {
  const iso = parseIsoDate(text.trim());
  if (iso) return iso;
  const m = text.trim().match(/^(\d{2})\.(\d{1,2})\.(\d{1,2})$/);
  if (!m) return null;
  const value = `20${m[1]}-${m[2]!.padStart(2, "0")}-${m[3]!.padStart(2, "0")}`;
  return Number.isNaN(Date.parse(value)) ? null : value;
}

/** 경기도 31개 시·군. 제목에는 '시' 없이 쓰이는 경우가 많아 접미사를 붙여 돌려준다. */
const GYEONGGI_SIGUNGU = [
  "수원", "성남", "고양", "용인", "부천", "안산", "안양", "남양주", "화성", "평택", "의정부", "시흥", "파주", "김포", "광명",
  "광주", "군포", "하남", "오산", "이천", "안성", "의왕", "양주", "구리", "포천", "여주", "동두천", "과천",
].map((name) => ({ keyword: name, sigungu: `${name}시` }));

GYEONGGI_SIGUNGU.push(
  { keyword: "가평", sigungu: "가평군" },
  { keyword: "양평", sigungu: "양평군" },
  { keyword: "연천", sigungu: "연천군" },
);

/** 지구/단지 별칭 → 시군 */
const ALIASES: Array<{ keyword: string; sigungu: string }> = [
  { keyword: "다산", sigungu: "남양주시" },
  { keyword: "동탄", sigungu: "화성시" },
  { keyword: "고덕", sigungu: "평택시" },
  { keyword: "광교", sigungu: "수원시" },
  { keyword: "교산", sigungu: "하남시" },
  { keyword: "냉천", sigungu: "안양시" },
  { keyword: "평촌", sigungu: "안양시" },
];

/** 공고 제목에 들어 있는 경기 시·군·구를 찾는다. */
export function guessGhSigungu(title: string): string | null {
  // 긴 키워드 우선 (예: '남양주' 가 '양주' 보다 먼저)
  const all = [...GYEONGGI_SIGUNGU, ...ALIASES].sort((a, b) => b.keyword.length - a.keyword.length);
  return all.find((c) => title.includes(c.keyword))?.sigungu ?? null;
}

function cellText(value: string): string {
  return value.replace(/\s+/g, " ").trim();
}

/** GH 주택청약센터 임대·매입임대 청약 목록 */
export const ghStrategy: BoardStrategy = {
  id: "gh",
  label: "GH경기주택도시공사",
  organization: "경기주택도시공사",
  sido: "경기",
  lists: [
    {
      maxPages: 12,
      url: (page: number) => `${APPLY}/sb/sr/sr7150/selectPbancRentHouseList.do?pageIndex=${page}`,
    },
    {
      maxPages: 8,
      url: (page: number) => `${APPLY}/sb/sr/sr7155/selectPbancRentHouseList.do?pageIndex=${page}`,
    },
  ],

  parseList(html: string, listUrl: string): BoardRow[] {
    const $ = cheerio.load(html);
    const purchase = listUrl.includes("sr7155");
    const rows: BoardRow[] = [];
    $("table.board_tbl tbody tr").each((_, tr) => {
      const cells = $(tr).find("td");
      if (cells.length < 8) return;
      const a = $(tr).find("a[data-pbancno], a[data-pbancNo]").first();
      const pbancNo = a.attr("data-pbancno") ?? a.attr("data-pbancNo");
      const knd = a.attr("data-pbanckndcd") ?? a.attr("data-pbancKndCd") ?? "01";
      if (!pbancNo) return;
      const title = a.text().replace(/\s+/g, " ").trim();
      if (!title) return;
      const region = cellText($(cells.get(3)!).text());
      const posted = parseIsoDate(cellText($(cells.get(5)!).text()));
      const endRaw = cellText($(cells.get(6)!).text());
      const status = cellText($(cells.get(7)!).text());
      const board = purchase ? "sr7155" : "sr7150";
      rows.push({
        externalId: `${board}-${pbancNo}`,
        title,
        postedDate: posted,
        detailUrl: `${APPLY}/sb/sr/${board}/selectPbancDetailView.do?pbancKndCd=${knd}&pbancNo=${pbancNo}`,
        applicationEnd: parseIsoDate(endRaw),
        closed: /마감|종료/.test(status),
        sigungu: region.endsWith("시") || region.endsWith("군") || region.endsWith("구") ? region : guessGhSigungu(`${region} ${title}`),
      });
    });
    return rows;
  },

  parseDetail(html: string): BoardDetail {
    return { text: htmlToPlain(html) };
  },

  parseAttachments: (html) => parseGhAttachments(html),

  guessSigungu: guessGhSigungu,

  resolveSupplyType(title: string): SupplyType | null {
    if (/경기\s*행복주택/.test(title)) return "happy_housing";
    if (/매입임대|장기전세/.test(title) && isYouthOnlyTitle(title)) return "youth_purchase_rental";
    if (/장기전세/.test(title)) return "long_term_jeonse";
    return null;
  },
};
