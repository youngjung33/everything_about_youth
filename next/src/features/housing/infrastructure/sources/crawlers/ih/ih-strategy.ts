import * as cheerio from "cheerio";
import { parseIsoDate } from "@/common/domain/date";
import type { SupplyType } from "@/features/housing/domain/enums";
import type { BoardDetail, BoardRow, BoardStrategy } from "../board-crawler";
import { parseIhAttachments } from "../board-attachments";
import { guessSigungu, INCHEON_SIGUNGU } from "../board-text";

const ORIGIN = "https://www.ih.co.kr";

/** iH 목록 행의 게시판 코드를 외부 id 로 바꾼다. 분양 글은 임대와 번호가 겹칠 수 있다. */
function ihExternalId(bcd: string, seq: string): string {
  return bcd === "sale_lease" ? `sale:${seq}` : seq;
}

/** iH 상세 주소를 목록 링크의 게시판 코드에 맞춘다. */
function ihDetailUrl(bcd: string, cate1: string, seq: string): string {
  if (bcd === "sale_lease") {
    return `${ORIGIN}/main/bbs/bbsMsgDetail.do?bcd=sale_lease&cate1=${cate1 || "a"}&msg_seq=${seq}`;
  }
  return `${ORIGIN}/main/bbs/bbsMsgDetail.do?bcd=notice&cate1=general&msg_seq=${seq}&pgdiv=general`;
}

/** iH 인천도시공사 '입주자모집공고' 게시판 (일반임대·분양) */
export const ihStrategy: BoardStrategy = {
  id: "ih",
  label: "iH인천도시공사",
  organization: "인천도시공사",
  sido: "인천",
  lists: [
    {
      maxPages: 10,
      url: (page: number) => `${ORIGIN}/main/bbs/bbsMsgList.do?bcd=notice&cate1=general&pgdiv=general&pgno=${page}`,
    },
    {
      maxPages: 6,
      url: (page: number) => `${ORIGIN}/main/bbs/bbsMsgList.do?bcd=sale_lease&cate1=a&pgno=${page}`,
    },
  ],

  parseList(html: string): BoardRow[] {
    const $ = cheerio.load(html);
    const rows: BoardRow[] = [];
    $("p.title a[href*='bbsMsgDetail']").each((_, a) => {
      const href = $(a).attr("href") ?? "";
      const params = new URL(href, ORIGIN).searchParams;
      const seq = params.get("msg_seq");
      const bcd = params.get("bcd") ?? "";
      if (!seq || (bcd !== "notice" && bcd !== "sale_lease")) return;
      const li = $(a).closest("li");
      const posted = parseIsoDate(li.find("li[title='작성일']").first().text());
      rows.push({
        externalId: ihExternalId(bcd, seq),
        title: $(a)
          .text()
          .replace(/\bnew\b/gi, "")
          .replace(/\s+/g, " ")
          .trim(),
        postedDate: posted,
        detailUrl: ihDetailUrl(bcd, params.get("cate1") ?? "", seq),
      });
    });
    return rows;
  },

  parseDetail(html: string): BoardDetail {
    const $ = cheerio.load(html);
    $("script, style").remove();
    const text = $("body").text();
    // 본문은 '작성일' 이후부터 의미가 있다 (상단 공유/네비게이션 텍스트 제거)
    const idx = text.indexOf("작성일");
    return { text: idx >= 0 ? text.slice(idx) : text };
  },

  parseAttachments: (html) => parseIhAttachments(html),

  guessSigungu: (title) => guessSigungu(title, INCHEON_SIGUNGU),

  resolveSupplyType(title: string): SupplyType | null {
    if (/천원주택/.test(title)) return "jeonse_rental";
    return null;
  },
};
