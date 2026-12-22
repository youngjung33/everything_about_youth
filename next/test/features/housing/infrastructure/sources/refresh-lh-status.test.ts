import { describe, expect, it } from "vitest";
import type { NoticeRepository } from "@/features/housing/application/ports/notice-repository";
import { RefreshLhOfficialStatus } from "@/features/housing/infrastructure/sources/lh/refresh-lh-status";

class StatusRepo implements Pick<NoticeRepository, "listLhStatusTargets" | "closeNoticeIds"> {
  closed: string[] = [];
  constructor(private readonly targets: Array<{ id: string; urls: string[] }>) {}
  async listLhStatusTargets() {
    return this.targets;
  }
  async closeNoticeIds(ids: readonly string[]) {
    this.closed.push(...ids);
    return ids.length;
  }
}

describe("RefreshLhOfficialStatus", () => {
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

