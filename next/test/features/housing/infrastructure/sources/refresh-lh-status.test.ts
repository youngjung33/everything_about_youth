import { describe, expect, it } from "vitest";
import type { NoticeRepository } from "@/features/housing/application/ports/notice-repository";
import { RefreshLhOfficialStatus } from "@/features/housing/infrastructure/sources/lh/refresh-lh-status";

class StatusRepo
  implements
    Pick<
      NoticeRepository,
      "listLhStatusTargets" | "closeNoticeIds" | "applyOfficialPeriod" | "applyOfficialWinnerDate" | "findById"
    >
{
  closed: string[] = [];
  applied: Array<{ id: string; start: string | null; end: string | null }> = [];
  winners: Array<{ id: string; date: string | null }> = [];
  constructor(
    private readonly targets: Array<{ id: string; urls: string[] }>,
    private readonly ends: Record<string, string | null> = {},
  ) {}
  async listLhStatusTargets() {
    return this.targets;
  }
  async findById(id: string) {
    if (!(id in this.ends) && !this.targets.some((target) => target.id === id)) return null;
    return { id, applicationEnd: this.ends[id] ?? null } as Awaited<ReturnType<NoticeRepository["findById"]>>;
  }
  async closeNoticeIds(ids: readonly string[]) {
    this.closed.push(...ids);
    return ids.length;
  }
  async applyOfficialPeriod(id: string, start: string | null, end: string | null) {
    this.applied.push({ id, start, end });
  }
  async applyOfficialWinnerDate(id: string, date: string | null) {
    this.winners.push({ id, date });
  }
}

describe("RefreshLhOfficialStatus", () => {
  it("마감일 당일 접수마감인데 공식 마감일을 어제로 당기면 실패한다", async () => {
    const repo = new StatusRepo([{ id: "yangsan", urls: ["https://lh/yangsan"] }], { yangsan: "2026-12-29" });
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async () => {
      return "공고상태 접수마감 접수기간 : 2026.12.28 ~ 2026.12.29";
    }).execute("2026-12-29");
    expect(repo.applied).toEqual([{ id: "yangsan", start: "2026-12-28", end: "2026-12-29" }]);
    expect(repo.closed).toEqual(["yangsan"]);
    expect((await repo.findById("yangsan"))?.applicationEnd).toBe("2026-12-29");
  });

  it("이전 회차만 접수마감이고 정정 상세가 공고중이면 닫으면 실패한다", async () => {
    const repo = new StatusRepo([{ id: "daejeon", urls: ["https://lh/old", "https://lh/fix"] }]);
    const html: Record<string, string> = {
      "https://lh/old": "공고상태접수마감",
      "https://lh/fix": "공고상태공고중",
    };
    const fetched: string[] = [];
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async (url) => {
      fetched.push(url);
      return html[url] ?? "";
    }).execute("2026-12-22");
    expect(fetched.sort()).toEqual(["https://lh/fix", "https://lh/old"]);
    expect(repo.closed).toEqual([]);
  });

  it("상세 조회가 실패하면 공고를 닫으면 실패한다", async () => {
    const repo = new StatusRepo([{ id: "keep", urls: ["https://lh/missing"] }]);
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async () => {
      throw new Error("timeout");
    }).execute("2026-12-22");
    expect(repo.closed).toEqual([]);
  });

  it("상태를 못 읽으면 공고를 닫으면 실패한다", async () => {
    const repo = new StatusRepo([{ id: "unread", urls: ["https://lh/blank"] }]);
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async (url) => {
      expect(url).toBe("https://lh/blank");
      return "<html>시스템안내</html>";
    }).execute("2026-12-22");
    expect(repo.closed).toEqual([]);
  });

  it("이미 마감된 공고를 공식기간 없이 어제 마감으로 다시 닫으면 실패한다", async () => {
    const repo = new StatusRepo([{ id: "old", urls: ["https://lh/old"] }], { old: "2026-10-23" });
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async () => {
      return "공고상태 접수마감";
    }).execute("2026-12-26");
    expect(repo.closed).toEqual([]);
    expect(repo.applied).toEqual([]);
  });

  it("공식 스크립트 접수기간을 버리고 어제 마감만 하면 실패한다", async () => {
    const repo = new StatusRepo([{ id: "gg", urls: ["https://lh/gg"] }], { gg: "2026-12-25" });
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async () => {
      return "공고상태 접수마감 var sbscAcpStDt = '2026.12.16'; var sbscAcpClsgDt = '2026.12.22';";
    }).execute("2026-12-26");
    expect(repo.applied).toEqual([{ id: "gg", start: "2026-12-16", end: "2026-12-22" }]);
    expect(repo.closed).toEqual([]);
  });

  it("9999 당첨자발표일을 저장하면 실패한다", async () => {
    const repo = new StatusRepo([{ id: "seoul", urls: ["https://lh/seoul"] }]);
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async () => {
      return "공고상태 접수마감 당첨자발표일 : 9999.01.01";
    }).execute("2026-12-26");
    expect(repo.winners).toEqual([{ id: "seoul", date: null }]);
  });

  it("공식 상세의 당첨자발표일을 버리고 마이홈 날짜를 남기면 실패한다", async () => {
    const repo = new StatusRepo([
      {
        id: "ulsan",
        urls: ["https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?panId=2015122300018799"],
      },
    ]);
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async () => {
      return "공고상태 접수마감 접수기간 : 2025.09.29 ~ 2025.10.01 당첨자발표일 : 2026.02.02";
    }).execute("2026-12-26");
    expect(repo.winners).toEqual([{ id: "ulsan", date: "2026-02-02" }]);
  });

  it("상세 조회가 실패하면 당첨자발표일을 바꾸면 실패한다", async () => {
    const repo = new StatusRepo([{ id: "keep", urls: ["https://lh/missing"] }]);
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async () => {
      throw new Error("timeout");
    }).execute("2026-12-22");
    expect(repo.winners).toEqual([]);
  });

  it("공고중인데 공식 접수 시작일을 버리면 실패한다", async () => {
    const repo = new StatusRepo([{ id: "gwangju", urls: ["https://lh/gwangju"] }]);
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async () => {
      return "공고상태 공고중 var sbscAcpStDt = '2027.01.04'; var sbscAcpClsgDt = '2027.01.06';";
    }).execute("2026-12-26");
    expect(repo.applied).toEqual([{ id: "gwangju", start: "2027-01-04", end: "2027-01-06" }]);
    expect(repo.closed).toEqual([]);
  });

  it("공고중 상세 조회가 실패하면 접수기간을 바꾸면 실패한다", async () => {
    const repo = new StatusRepo([{ id: "keep-open", urls: ["https://lh/missing"] }]);
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async () => {
      throw new Error("timeout");
    }).execute("2026-12-26");
    expect(repo.applied).toEqual([]);
    expect(repo.closed).toEqual([]);
  });

  it("여러 회차 중 첫 상세 기간만 쓰면 실패한다", async () => {
    const repo = new StatusRepo([{ id: "multi", urls: ["https://lh/a", "https://lh/b"] }]);
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async (url) => {
      if (url.endsWith("/a")) return "공고상태 공고중 접수기간 : 2026.12.30 ~ 2026.12.30";
      return "공고상태 공고중 접수기간 : 2026.12.29 ~ 2026.12.30";
    }).execute("2026-12-26");
    expect(repo.applied).toEqual([{ id: "multi", start: "2026-12-29", end: "2026-12-30" }]);
  });

  it("공고중 본문 접수기간을 버리고 시작일을 비우면 실패한다", async () => {
    const repo = new StatusRepo([{ id: "seonun", urls: ["https://lh/seonun"] }]);
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async () => {
      return "공고상태 공고중 접수기간 : 2026.12.28 ~ 2026.12.29 서류접수기간 : 2027.01.14 ~ 2027.01.16";
    }).execute("2026-12-26");
    expect(repo.applied).toEqual([{ id: "seonun", start: "2026-12-28", end: "2026-12-29" }]);
    expect(repo.closed).toEqual([]);
  });

  it("공식 상세가 접수마감인데 공식 접수기간을 버리고 어제 마감만 하면 실패한다", async () => {
    const repo = new StatusRepo([
      {
        id: "ulsan",
        urls: ["https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?panId=2015122300018799"],
      },
    ]);
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async () => {
      return "공고상태 접수마감 접수기간 : 2025.09.29 ~ 2025.10.01 서류접수기간 : 2025.10.21 ~ 2025.10.24";
    }).execute("2026-12-26");
    expect(repo.applied).toEqual([{ id: "ulsan", start: "2025-09-29", end: "2025-10-01" }]);
    expect(repo.closed).toEqual([]);
  });

  it("모든 상세가 접수마감이면 어제 마감으로 닫는다", async () => {
    const repo = new StatusRepo([{ id: "hanam", urls: ["https://lh/a", "https://lh/b"] }]);
    const fetched: string[] = [];
    await new RefreshLhOfficialStatus(repo as unknown as NoticeRepository, async (url) => {
      fetched.push(url);
      return url.startsWith("https://lh/") ? "공고상태접수마감" : "";
    }).execute("2026-12-22");
    expect(fetched.sort()).toEqual(["https://lh/a", "https://lh/b"]);
    expect(repo.closed).toEqual(["hanam"]);
  });
});

