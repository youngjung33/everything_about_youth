import { describe, expect, it } from "vitest";
import {
  FeatureFlags,
  UnknownFeatureError,
  type FeatureFlagStore,
} from "@/common/application/feature-flags";
import { silentLogger, type Clock } from "@/common/application/system";
import { canOpenFeatureFlags } from "@/features/admin/domain/permissions";
import {
  applyFeatureFlagCommand,
  featureFlagRows,
  parseFeatureFlagCommand,
} from "@/features/admin/presentation/admin-feature-flags";

class MemoryStore implements FeatureFlagStore {
  data: Record<string, boolean> = {};
  async getOverrides() {
    return { ...this.data };
  }
  async setOverride(id: string, enabled: boolean) {
    this.data[id] = enabled;
  }
  async clearOverride(id: string) {
    delete this.data[id];
  }
}

const clock: Clock = { now: () => new Date("2026-12-05T00:00:00Z") };

function flags() {
  return new FeatureFlags([{ id: "housing", defaultEnabled: true }], new MemoryStore(), clock, silentLogger);
}

describe("서비스 켜기", () => {
  it("viewer·operator·admin 은 서비스 켜기 화면을 거절한다", () => {
    expect(canOpenFeatureFlags({ isRoot: false, role: "viewer" })).toBe(false);
    expect(canOpenFeatureFlags({ isRoot: false, role: "operator" })).toBe(false);
    expect(canOpenFeatureFlags({ isRoot: false, role: "admin" })).toBe(false);
  });

  it("본문이 없으면 명령을 거절한다", () => {
    expect(() => parseFeatureFlagCommand(null)).toThrow(/본문/);
  });

  it("서비스 id 가 없으면 명령을 거절한다", () => {
    expect(() => parseFeatureFlagCommand({ enabled: false })).toThrow(/id/);
  });

  it("켜짐 값도 기본값 되돌리기도 없으면 명령을 거절한다", () => {
    expect(() => parseFeatureFlagCommand({ id: "housing" })).toThrow(/켜짐/);
  });

  it("없는 서비스는 저장을 거절한다", async () => {
    await expect(applyFeatureFlagCommand(flags(), { id: "nope", enabled: false })).rejects.toBeInstanceOf(
      UnknownFeatureError,
    );
  });

  it("루트와 최고 관리자는 서비스 켜기 화면을 연다", () => {
    expect(canOpenFeatureFlags({ isRoot: true, role: "viewer" })).toBe(true);
    expect(canOpenFeatureFlags({ isRoot: false, role: "super" })).toBe(true);
  });

  it("끄기 명령을 읽고 저장한다", async () => {
    const command = parseFeatureFlagCommand({ id: " housing ", enabled: false, reset: false });
    expect(command).toEqual({ id: "housing", enabled: false });
    const store = new MemoryStore();
    const writer = new FeatureFlags([{ id: "housing", defaultEnabled: true }], store, clock, silentLogger);
    await applyFeatureFlagCommand(writer, command);
    expect((await writer.list())[0]?.enabled).toBe(false);
    expect((await writer.list())[0]?.overridden).toBe(true);
  });

  it("기본값으로 되돌리는 명령이 켜짐 값보다 우선한다", async () => {
    const command = parseFeatureFlagCommand({ id: "housing", enabled: false, reset: true });
    expect(command).toEqual({ id: "housing", reset: true });
    const store = new MemoryStore();
    store.data.housing = false;
    const writer = new FeatureFlags([{ id: "housing", defaultEnabled: true }], store, clock, silentLogger);
    await applyFeatureFlagCommand(writer, command);
    expect((await writer.list())[0]?.enabled).toBe(true);
    expect((await writer.list())[0]?.overridden).toBe(false);
  });

  it("화면 행은 서비스 이름을 붙인다", () => {
    const rows = featureFlagRows([
      { id: "finance", enabled: true, defaultEnabled: true, overridden: false },
    ]);
    expect(rows[0]?.label).toBe("청년 주거·자금");
  });
});
