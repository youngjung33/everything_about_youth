import { describe, expect, it, vi } from "vitest";
import { KeepFreshHousingCatalog } from "@/features/housing/application/keep-fresh-catalog";

const silentLogger = { info: vi.fn(), warn: vi.fn(), error: vi.fn() };

describe("KeepFreshHousingCatalog", () => {
  it("최근 수집이 있으면 다시 수집하면 실패한다", async () => {
    const run = vi.fn(async () => {});
    const catalog = new KeepFreshHousingCatalog({
      staleMs: 30 * 60_000,
      lastSuccessAt: async () => "2026-12-26T14:40:00.000Z",
      now: () => new Date("2026-12-26T14:50:00.000Z"),
      run,
      logger: silentLogger,
    });
    expect(await catalog.execute()).toBe("fresh");
    expect(run).not.toHaveBeenCalled();
  });

  it("수집이 진행 중이면 다시 시작하면 실패한다", async () => {
    let release: () => void = () => {};
    const run = vi.fn(
      () =>
        new Promise<void>((resolve) => {
          release = resolve;
        }),
    );
    const catalog = new KeepFreshHousingCatalog({
      staleMs: 30 * 60_000,
      lastSuccessAt: async () => null,
      now: () => new Date("2026-12-26T14:50:00.000Z"),
      run,
      logger: silentLogger,
    });
    const first = catalog.execute();
    await Promise.resolve();
    expect(await catalog.execute()).toBe("busy");
    release();
    expect(await first).toBe("ran");
    expect(run).toHaveBeenCalledTimes(1);
  });

  it("수집이 실패해도 호출을 막으면 실패한다", async () => {
    const catalog = new KeepFreshHousingCatalog({
      staleMs: 30 * 60_000,
      lastSuccessAt: async () => null,
      now: () => new Date("2026-12-26T14:50:00.000Z"),
      run: async () => {
        throw new Error("timeout");
      },
      logger: silentLogger,
    });
    await expect(catalog.execute()).resolves.toBe("failed");
  });

  it("수집 기록이 없으면 수집한다", async () => {
    const run = vi.fn(async () => {});
    const catalog = new KeepFreshHousingCatalog({
      staleMs: 30 * 60_000,
      lastSuccessAt: async () => null,
      now: () => new Date("2026-12-26T14:50:00.000Z"),
      run,
      logger: silentLogger,
    });
    expect(await catalog.execute()).toBe("ran");
    expect(run).toHaveBeenCalledTimes(1);
  });

  it("마지막 수집이 오래되면 수집한다", async () => {
    const run = vi.fn(async () => {});
    const catalog = new KeepFreshHousingCatalog({
      staleMs: 30 * 60_000,
      lastSuccessAt: async () => "2026-12-26T13:00:00.000Z",
      now: () => new Date("2026-12-26T14:50:00.000Z"),
      run,
      logger: silentLogger,
    });
    expect(await catalog.execute()).toBe("ran");
  });

  it("한국 날짜가 바뀌면 수집한다", async () => {
    const run = vi.fn(async () => {});
    const catalog = new KeepFreshHousingCatalog({
      staleMs: 30 * 60_000,
      lastSuccessAt: async () => "2026-12-25T14:50:00.000Z",
      now: () => new Date("2026-12-25T15:10:00.000Z"),
      run,
      logger: silentLogger,
    });
    expect(await catalog.execute()).toBe("ran");
  });
});
