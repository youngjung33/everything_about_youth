import { describe, expect, it } from "vitest";
import type { Notice, NoticeSourceRef } from "@/features/housing/domain/notice";
import { OfficialPeriodResolver } from "@/features/housing/infrastructure/sources/official-period-resolver";

const TODAY = "2026-12-28";
const LH = "https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?panId=1";

const ref = (over: Partial<NoticeSourceRef>): NoticeSourceRef => ({
  source: "lh",
  externalId: "1",
  url: null,
  raw: {},
  fetchedAt: "",
  ...over,
});
const notice = (sources: NoticeSourceRef[], over: Partial<Notice> = {}): Notice => ({
  id: "n1",
  mergeKey: "k",
  title: "영주시 드림주택 입주자 모집 공고",
  organization: "기관",
  supplyType: "other",
  housingTypes: [],
  regions: [],
  applicationStart: null,
  applicationEnd: "2027-01-31",
  announcementDate: null,
  winnerAnnouncementDate: null,
  totalHouseholds: null,
  eligibilityText: null,
  url: null,
  complexes: [],
  sources,
  ...over,
});
const myhome = (pcUrl: string | null) => ref({ source: "myhome", raw: [{ pcUrl }] });
const pages = (map: Record<string, string>) => async (url: string) => {
  const html = map[url];
  if (html === undefined) throw new Error(`timeout ${url}`);
  return html;
};

describe("OfficialPeriodResolver", () => {
  it("LH 상세 조회 실패를 기간 없음으로 보면 실패한다", async () => {
    expect(await new OfficialPeriodResolver(pages({})).check(notice([ref({ url: LH })]), TODAY)).toEqual({ status: "failed" });
  });

  it("LH 상세 상태를 못 읽었는데 확인했다고 하면 실패한다", async () => {
    const resolver = new OfficialPeriodResolver(pages({ [LH]: "<html>시스템안내</html>" }));
    expect(await resolver.check(notice([ref({ url: LH })]), TODAY)).toEqual({ status: "failed" });
  });

  it("기관 원문 조회 실패를 기간 없음으로 보면 실패한다", async () => {
    const resolver = new OfficialPeriodResolver(pages({}));
    expect(await resolver.check(notice([myhome("https://agency.example/a")]), TODAY)).toEqual({ status: "failed" });
  });

  it("마감일 당일 LH 가 접수마감인데 공식 마감일을 어제로 바꾸면 실패한다", async () => {
    const resolver = new OfficialPeriodResolver(
      pages({ [LH]: "공고상태 접수마감 접수기간 : 2026.12.28 ~ 2026.12.29" }),
    );
    expect(
      await resolver.check(notice([ref({ url: LH })], { applicationStart: "2026-12-28", applicationEnd: "2026-12-29" }), "2026-12-29"),
    ).toMatchObject({ status: "confirmed", start: "2026-12-28", end: "2026-12-29", closed: true });
  });

  it("LH 가 접수마감인데 남은 공식 마감일을 어제로 덮으면 실패한다", async () => {
    const resolver = new OfficialPeriodResolver(pages({ [LH]: "공고상태 접수마감" }));
    expect(await resolver.check(notice([ref({ url: LH })]), TODAY)).toMatchObject({
      status: "confirmed",
      end: "2027-01-31",
      closed: true,
    });
  });

  it("원문에 기간이 없거나 확인할 원문이 없으면 unknown 이다", async () => {
    const resolver = new OfficialPeriodResolver(pages({ "https://agency.example/a": "모집 안내", [LH]: "공고상태 공고중" }));
    expect(await resolver.check(notice([myhome("https://agency.example/a")]), TODAY)).toEqual({ status: "unknown" });
    expect(await resolver.check(notice([ref({ url: LH })]), TODAY)).toEqual({ status: "unknown" });
    expect(await resolver.check(notice([myhome(null)]), TODAY)).toEqual({ status: "unknown" });
    expect(await resolver.check(notice([ref({ source: "sh", url: "https://sh.example/1" })]), TODAY)).toEqual({ status: "unknown" });
  });

  it("LH 상세와 기관 원문의 접수기간을 돌려준다", async () => {
    const resolver = new OfficialPeriodResolver(
      pages({
        [LH]: "공고상태 공고중 접수기간 : 2027.01.04 ~ 2027.01.06 당첨자발표일 : 2027.02.02",
        "https://agency.example/a": "신청접수 : 2026. 10.07(수) ~ 10.08(목)",
      }),
    );
    expect(await resolver.check(notice([ref({ url: LH })]), TODAY)).toEqual({
      status: "confirmed",
      start: "2027-01-04",
      end: "2027-01-06",
      winner: "2027-02-02",
      closed: false,
    });
    expect(await resolver.check(notice([myhome("https://agency.example/a")]), TODAY)).toEqual({
      status: "confirmed",
      start: "2026-10-07",
      end: "2026-10-08",
    });
  });
});
