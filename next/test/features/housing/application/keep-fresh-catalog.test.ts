import { describe, expect, it, vi } from "vitest";
import { KeepFreshHousingCatalog, type KeepFreshHousingCatalogDeps } from "@/features/housing/application/keep-fresh-catalog";
import type { SourceFreshness } from "@/features/housing/application/ports/sync-run-repository";
import type { SourceId } from "@/features/housing/domain/enums";

const silentLogger = { info: vi.fn(), warn: vi.fn(), error: vi.fn() };
const NOW = "2026-12-26T14:50:00.000Z";

const row = (source: SourceId, over: Partial<SourceFreshness> = {}): SourceFreshness => ({
  source,
  lastSuccessAt: "2026-12-26T14:40:00.000Z",
  lastAttemptAt: "2026-12-26T14:40:00.000Z",
  failures: 0,
  ...over,
});

function setup(over: Partial<KeepFreshHousingCatalogDeps> = {}) {
  const run = vi.fn<(ids: SourceId[]) => Promise<void>>(async () => {});
  const deps: KeepFreshHousingCatalogDeps = {
    staleMs: 30 * 60_000,
    retryMs: 5 * 60_000,
    sources: ["lh", "sh"],
    freshness: async () => [row("lh"), row("sh")],
    now: () => new Date(NOW),
    run,
    logger: silentLogger,
    ...over,
  };
  return { run, catalog: new KeepFreshHousingCatalog(deps) };
}

describe("KeepFreshHousingCatalog", () => {
  it("모든 소스가 최신인데 다시 수집하면 실패한다", async () => {
    const { run, catalog } = setup();
    expect(await catalog.execute()).toBe("fresh");
    expect(run).not.toHaveBeenCalled();
  });

  it("한 소스만 성공했는데 전체를 최신으로 보면 실패한다", async () => {
    const { run, catalog } = setup({
      freshness: async () => [
        row("lh", { lastSuccessAt: "2026-12-26T10:00:00.000Z", lastAttemptAt: "2026-12-26T14:30:00.000Z", failures: 1 }),
        row("sh"),
      ],
    });
    expect(await catalog.execute()).toBe("ran");
    expect(run).toHaveBeenCalledWith(["lh"]);
  });

  it("방금 실패한 소스를 요청마다 다시 수집하면 실패한다", async () => {
    const failed = { lastSuccessAt: null, lastAttemptAt: "2026-12-26T14:48:00.000Z", failures: 1 };
    const { run, catalog } = setup({ freshness: async () => [row("lh", failed), row("sh", failed)] });
    expect(await catalog.execute()).toBe("waiting");
    expect(run).not.toHaveBeenCalled();
  });

  it("실패가 이어지는데 재시도 간격이 늘지 않으면 실패한다", async () => {
    const attempt = (failures: number, minutesAgo: number) =>
      setup({
        sources: ["lh"],
        freshness: async () => [
          row("lh", { lastSuccessAt: null, failures, lastAttemptAt: new Date(Date.parse(NOW) - minutesAgo * 60_000).toISOString() }),
        ],
      }).catalog.execute();
    expect(await attempt(1, 6)).toBe("ran");
    expect(await attempt(3, 6)).toBe("waiting");
    expect(await attempt(3, 21)).toBe("ran");
    // 간격은 staleMs 를 넘지 않는다
    expect(await attempt(50, 31)).toBe("ran");
  });

  it("수집이 진행 중이면 다시 시작하면 실패한다", async () => {
    let release: () => void = () => {};
    const run = vi.fn(
      () =>
        new Promise<void>((resolve) => {
          release = resolve;
        }),
    );
    const { catalog } = setup({ freshness: async () => [], run });
    const first = catalog.execute();
    await Promise.resolve();
    expect(await catalog.execute()).toBe("busy");
    release();
    expect(await first).toBe("ran");
    expect(run).toHaveBeenCalledTimes(1);
  });

  it("수집이 예외로 끝난 직후 곧바로 다시 수집하면 실패한다", async () => {
    let now = Date.parse(NOW);
    const run = vi.fn(async () => {
      throw new Error("timeout");
    });
    const { catalog } = setup({ freshness: async () => [], run, now: () => new Date(now) });
    await expect(catalog.execute()).resolves.toBe("failed");
    expect(await catalog.execute()).toBe("waiting");
    now += 6 * 60_000;
    expect(await catalog.execute()).toBe("failed");
    expect(run).toHaveBeenCalledTimes(2);
  });

  it("수집 이력을 읽지 못하면 호출을 막지 않고 실패로 끝낸다", async () => {
    const { run, catalog } = setup({
      freshness: async () => {
        throw new Error("db locked");
      },
    });
    expect(await catalog.execute()).toBe("failed");
    expect(run).not.toHaveBeenCalled();
  });

  it("수집 기록이 없으면 모든 소스를 수집한다", async () => {
    const { run, catalog } = setup({ freshness: async () => [] });
    expect(await catalog.execute()).toBe("ran");
    expect(run).toHaveBeenCalledWith(["lh", "sh"]);
  });

  it("마지막 수집이 오래되면 수집한다", async () => {
    const old = { lastSuccessAt: "2026-12-26T13:00:00.000Z", lastAttemptAt: "2026-12-26T13:00:00.000Z" };
    const { run, catalog } = setup({ freshness: async () => [row("lh", old), row("sh")] });
    expect(await catalog.execute()).toBe("ran");
    expect(run).toHaveBeenCalledWith(["lh"]);
  });

  it("한국 날짜가 바뀌면 수집한다", async () => {
    const before = { lastSuccessAt: "2026-12-25T14:50:00.000Z", lastAttemptAt: "2026-12-25T14:50:00.000Z" };
    const { catalog } = setup({
      freshness: async () => [row("lh", before), row("sh", before)],
      now: () => new Date("2026-12-25T15:10:00.000Z"),
    });
    expect(await catalog.execute()).toBe("ran");
  });
});
