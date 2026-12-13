import { describe, expect, it } from "vitest";
import type { Clock } from "@/common/application/system";
import { createScheme } from "@/features/finance/domain/identity";
import type { FinanceSchemeDraft } from "@/features/finance/domain/scheme";
import type { SchemeRepository } from "@/features/finance/application/ports/scheme-repository";
import { GetSchemeDetail } from "@/features/finance/application/use-cases/get-scheme-detail";

const clock: Clock = { now: () => new Date("2026-10-12T03:00:00Z") };

const draft = (): FinanceSchemeDraft => ({
  title: "테스트",
  organization: "기관",
  productTypeId: "jeonse_loan",
  tags: [],
  regions: [{ sido: "서울", sigungu: null }],
  applicationStart: "2026-10-01",
  applicationEnd: "2026-10-20",
  announcementDate: null,
  summary: "요약",
  url: "https://example.com",
  sources: [{ source: "demo", externalId: "1", url: null, raw: {}, fetchedAt: "2026-10-11T00:00:00.000Z" }],
});

class FakeRepo implements SchemeRepository {
  constructor(private readonly store: ReturnType<typeof createScheme>[]) {}
  async search() {
    return { items: [], total: 0 };
  }
  async findById(id: string) {
    return this.store.find((p) => p.id === id) ?? null;
  }
  async findByIds(ids: string[]) {
    const out = [];
    for (const id of ids) {
      const item = await this.findById(id);
      if (item) out.push(item);
    }
    return out;
  }
  async findExistingFor() {
    return [];
  }
  async upsertMany() {
    return { inserted: 0, updated: 0 };
  }
}

describe("GetSchemeDetail", () => {
  it("없는 id 는 null", async () => {
    const uc = new GetSchemeDetail(new FakeRepo([]), clock);
    await expect(uc.execute("missing")).resolves.toBeNull();
  });

  it("있으면 program·status 를 돌려준다", async () => {
    const scheme = createScheme(draft());
    const uc = new GetSchemeDetail(new FakeRepo([scheme]), clock);
    const item = await uc.execute(scheme.id);
    expect(item?.program.id).toBe(scheme.id);
    expect(item?.status).toBe("open");
  });
});
