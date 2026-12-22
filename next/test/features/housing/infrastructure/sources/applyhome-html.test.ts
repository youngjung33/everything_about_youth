import { describe, expect, it } from "vitest";
import { ApplyhomeSource } from "@/features/housing/infrastructure/sources/applyhome/applyhome-source";
import {
  mapApplyhomeHtmlRow,
  parseApplyhomeListHtml,
} from "@/features/housing/infrastructure/sources/applyhome/applyhome-html";

const APT_HTML = `
<table><tbody>
<tr data-pbno="2026000651" data-hmno="2026000651" data-honm="영등포자이 디그니티(조합원 취소분)">
  <td>서울</td><td>민영</td><td>분양주택</td>
  <td class="txt_l"><a href="#b"><b>영등포자이 디그니티(조합원 취소분)</b></a></td>
  <td>지에스건설 주식회사</td><td>☎ 02-2052-0180</td>
  <td>2026-12-23</td><td>2027-01-04 ~ 2027-01-06</td><td>2027-01-12</td>
  <td>사업주체문의</td><td>경쟁률</td>
</tr>
</tbody></table>`;

const REMNDR_HTML = `
<table><tbody>
<tr data-pbno="2026930052" data-hmno="2026930052" data-honm="평택지제역자이">
  <td>경기</td><td>불법행위 재공급</td>
  <td>평택지제역자이</td><td>교보자산신탁(주)</td>
  <td>2026-12-23</td><td>2026-12-28 ~ 2026-12-28</td><td>2027-01-04</td><td>경쟁률</td>
</tr>
<tr data-pbno="2026930053" data-hmno="2026930053" data-honm="해링턴 플레이스 문래">
  <td>서울</td><td>무순위(사후)</td>
  <td>해링턴 플레이스 문래</td><td>우리자산신탁 주식회사</td>
  <td>2026-12-23</td><td>2026-12-28 ~ 2026-12-28</td><td>2027-01-04</td><td>경쟁률</td>
</tr>
<tr data-pbno="2026940273" data-hmno="2026940273" data-honm="서울대벤처타운역 푸르지오">
  <td>서울</td><td>임의공급</td>
  <td>서울대벤처타운역 푸르지오</td><td>신림3재정비촉진구역주택재개발정비사업조합</td>
  <td>2026-12-10</td><td>2026-12-14 ~ 2026-12-14</td><td>2026-12-17</td><td>경쟁률</td>
</tr>
</tbody></table>`;

const OTHER_HTML = `
<table><tbody>
<tr data-pbno="2026950101" data-hmno="2026950101" data-honm="왕십리역 어반홈스 A동">
  <td>서울</td><td>오피스텔</td>
  <td>왕십리역 어반홈스 A동</td><td>교보자산신탁(주)</td><td>☎ 1668-1252</td>
  <td>2026-12-04</td><td>2026-12-09 ~ 2026-12-15</td><td>2026-12-18</td><td>경쟁률</td>
</tr>
</tbody></table>`;

describe("청약홈 공식 목록", () => {
  it("주택관리번호가 없는 행을 공고로 넣으면 실패한다", () => {
    const html = `<table><tbody><tr><td>서울</td><td>민영</td><td>분양주택</td><td>이름없는집</td></tr></tbody></table>`;
    expect(parseApplyhomeListHtml(html, "apt")).toEqual([]);
  });

  it("접수기간이 없는 공식 목록 행을 접수중으로 넣으면 실패한다", () => {
    const html = `
      <table><tbody>
        <tr data-pbno="1" data-hmno="1" data-honm="기간없는집">
          <td>서울</td><td>민영</td><td>분양주택</td><td>기간없는집</td><td>시행사</td><td>☎</td>
          <td>2026-12-23</td><td></td><td>2027-01-12</td><td></td><td></td>
        </tr>
      </tbody></table>`;
    const rows = parseApplyhomeListHtml(html, "apt");
    expect(rows).toHaveLength(1);
    expect(mapApplyhomeHtmlRow(rows[0]!, { fetchedAt: "2026-12-23T00:00:00.000Z" })).toBeNull();
  });

  it("공식 목록 조회가 실패해도 API 공고는 남아야 한다", async () => {
    const source = new ApplyhomeSource({
      serviceKey: "key",
      delayMs: 0,
      getText: async (url) => {
        if (url.includes("getAPTLttotPblancDetail")) {
          return JSON.stringify({
            data: [
              {
                HOUSE_MANAGE_NO: "2026000090",
                PBLANC_NO: "2026000090",
                HOUSE_NM: "중흥S-클래스 여수",
                HOUSE_DTL_SECD_NM: "민영",
                SUBSCRPT_AREA_CODE_NM: "전남",
                RCRIT_PBLANC_DE: "2026-10-01",
                RCEPT_BGNDE: "2026-10-15",
                RCEPT_ENDDE: "2026-10-16",
              },
            ],
          });
        }
        return JSON.stringify({ data: [] });
      },
      getHtml: async () => {
        throw new Error("html down");
      },
    });
    const drafts = await source.fetchNotices({ fetchedAt: "2026-10-13T00:00:00.000Z" });
    expect(drafts.map((d) => d.title)).toEqual(["중흥S-클래스 여수"]);
  });

  it("잔여세대 API가 비어도 공식 목록의 당일 공고를 빼먹으면 실패한다", async () => {
    const source = new ApplyhomeSource({
      serviceKey: "key",
      delayMs: 0,
      getText: async () => JSON.stringify({ data: [] }),
      getHtml: async (url) => {
        if (url.includes("selectAPTRemndrLttotPblancListView.do")) return REMNDR_HTML;
        return "<table><tbody></tbody></table>";
      },
    });
    const drafts = await source.fetchNotices({ fetchedAt: "2026-12-23T00:00:00.000Z" });
    expect(drafts.some((d) => d.title === "평택지제역자이")).toBe(true);
    expect(drafts.some((d) => d.title === "해링턴 플레이스 문래")).toBe(true);
    const optional = drafts.find((d) => d.title === "서울대벤처타운역 푸르지오");
    expect(optional?.sources[0]?.externalId).toBe("opt:2026940273:2026940273");
  });

  it("API에 없는 공식 APT 당일 공고를 빼먹으면 실패한다", async () => {
    const source = new ApplyhomeSource({
      serviceKey: "key",
      delayMs: 0,
      getText: async () => JSON.stringify({ data: [] }),
      getHtml: async (url) => {
        if (url.includes("selectAPTLttotPblancListView.do")) return APT_HTML;
        return "<table><tbody></tbody></table>";
      },
    });
    const drafts = await source.fetchNotices({ fetchedAt: "2026-12-23T00:00:00.000Z" });
    const found = drafts.find((d) => d.title.includes("영등포자이 디그니티"));
    expect(found).toMatchObject({
      applicationStart: "2027-01-04",
      applicationEnd: "2027-01-06",
      announcementDate: "2026-12-23",
      regions: [{ sido: "서울", sigungu: null }],
    });
    expect(found?.sources[0]?.externalId).toBe("apt:2026000651:2026000651");
  });

  it("API가 이미 가진 공고를 공식 목록이 덮어쓰면 실패한다", async () => {
    const source = new ApplyhomeSource({
      serviceKey: "key",
      delayMs: 0,
      getText: async (url) => {
        if (url.includes("getAPTLttotPblancDetail")) {
          return JSON.stringify({
            data: [
              {
                HOUSE_MANAGE_NO: "2026000651",
                PBLANC_NO: "2026000651",
                HOUSE_NM: "영등포자이 디그니티(조합원 취소분)",
                HOUSE_DTL_SECD_NM: "민영",
                SUBSCRPT_AREA_CODE_NM: "서울",
                HSSPLY_ADRES: "서울특별시 영등포구",
                RCRIT_PBLANC_DE: "2026-12-23",
                RCEPT_BGNDE: "2027-01-04",
                RCEPT_ENDDE: "2027-01-06",
                TOT_SUPLY_HSHLDCO: "12",
              },
            ],
          });
        }
        return JSON.stringify({ data: [] });
      },
      getHtml: async (url) => {
        if (url.includes("selectAPTLttotPblancListView.do")) return APT_HTML;
        return "<table><tbody></tbody></table>";
      },
    });
    const drafts = await source.fetchNotices({ fetchedAt: "2026-12-23T00:00:00.000Z" });
    const found = drafts.filter((d) => d.sources[0]?.externalId === "apt:2026000651:2026000651");
    expect(found).toHaveLength(1);
    expect(found[0]?.totalHouseholds).toBe(12);
    expect(found[0]?.complexes[0]?.address).toBe("서울특별시 영등포구");
  });

  it("공식 APT 목록 행을 공고로 읽는다", () => {
    const [row] = parseApplyhomeListHtml(APT_HTML, "apt");
    const draft = mapApplyhomeHtmlRow(row!, { fetchedAt: "2026-12-23T00:00:00.000Z" })!;
    expect(draft.title).toBe("영등포자이 디그니티(조합원 취소분)");
    expect(draft.organization).toBe("지에스건설 주식회사");
    expect(draft.supplyType).toBe("private_sale");
    expect(draft.url).toContain("houseManageNo=2026000651");
  });

  it("오피스텔 공식 목록 행을 공고로 읽는다", () => {
    const [row] = parseApplyhomeListHtml(OTHER_HTML, "other");
    const draft = mapApplyhomeHtmlRow(row!, { fetchedAt: "2026-12-23T00:00:00.000Z" })!;
    expect(draft.housingTypes).toEqual(["officetel"]);
    expect(draft.sources[0]?.externalId).toBe("urbty:2026950101:2026950101");
  });
});
