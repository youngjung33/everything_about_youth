import { describe, expect, it } from "vitest";
import type { NoticeRepository } from "@/features/housing/application/ports/notice-repository";
import { RefreshOfficialApplicationPeriod } from "@/features/housing/infrastructure/sources/myhome/refresh-official-period";

class PeriodRepo implements Pick<NoticeRepository, "listOfficialPeriodTargets" | "applyOfficialPeriod"> {
  applied: Array<{ id: string; start: string | null; end: string | null }> = [];
  constructor(private readonly targets: Array<{ id: string; title: string; urls: string[] }>) {}
  async listOfficialPeriodTargets() {
    return this.targets;
  }
  async applyOfficialPeriod(id: string, start: string | null, end: string | null) {
    this.applied.push({ id, start, end });
  }
}

describe("RefreshOfficialApplicationPeriod", () => {
  it("공식 페이지 조회가 실패하면 날짜를 바꾸면 실패한다", async () => {
    const repo = new PeriodRepo([
      { id: "anyang", title: "안양시 청년임대주택 모집공고", urls: ["https://agency.example/"] },
    ]);
    await new RefreshOfficialApplicationPeriod(repo as unknown as NoticeRepository, async () => {
      throw new Error("timeout");
    }).execute("2026-12-23");
    expect(repo.applied).toEqual([]);
  });

  it("공식 기간을 못 읽으면 날짜를 바꾸면 실패한다", async () => {
    const repo = new PeriodRepo([
      { id: "blank", title: "안내만 있는 공고", urls: ["https://agency.example/notice"] },
    ]);
    await new RefreshOfficialApplicationPeriod(repo as unknown as NoticeRepository, async () => {
      return "<html>모집 안내만 있고 날짜 없음</html>";
    }).execute("2026-12-23");
    expect(repo.applied).toEqual([]);
  });

  it("누리집 첫 화면에 기간이 없어도 공지 상세의 청약접수를 반영한다", async () => {
    const repo = new PeriodRepo([
      {
        id: "anyang",
        title: "안양시 청년임대주택(행복주택) 예비입주자(우선공급) 모집공고(삼신6차,비산초교)",
        urls: ["https://auchome.example/"],
      },
    ]);
    const pages: Record<string, string> = {
      "https://auchome.example/": `<html><script>url : "/jsp/guser/notice_list.jsp"</script></html>`,
      "https://auchome.example/jsp/guser/notice_list.jsp":
        `<a href="javaScript:notice_view('281');">청년임대주택(행복주택) 예비입주자(우선공급) 모집 공고(삼신6차, 비산초교 주변)</a>`,
      "https://auchome.example/jsp/guser/notice_view.jsp?Noticeid=281":
        "1. 청약접수 : 2026.12.14.(월)~12.18.(금)",
    };
    await new RefreshOfficialApplicationPeriod(repo as unknown as NoticeRepository, async (url) => {
      const html = pages[url];
      if (!html) throw new Error(`missing ${url}`);
      return html;
    }).execute("2026-12-23");
    expect(repo.applied).toEqual([{ id: "anyang", start: "2026-12-14", end: "2026-12-18" }]);
  });

  it("기관 상세의 신청접수 기간으로 마이홈 날짜를 고친다", async () => {
    const repo = new PeriodRepo([
      {
        id: "yeongju",
        title: "2026년 영주시 드림주택(청년 매입임대주택) 입주자 및 예비입주자 모집 공고",
        urls: ["https://gbdc.example/boardview"],
      },
    ]);
    await new RefreshOfficialApplicationPeriod(repo as unknown as NoticeRepository, async () => {
      return "❍ 신청접수 : 2026. 10.07(수) ~ 10.08(목)";
    }).execute("2026-12-23");
    expect(repo.applied).toEqual([{ id: "yeongju", start: "2026-10-07", end: "2026-10-08" }]);
  });
});
