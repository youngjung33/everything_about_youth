import { describe, expect, it } from "vitest";
import { CuratedSource } from "@/features/benefits/infrastructure/sources/curated/curated-source";

describe("benefits CuratedSource", () => {
  it("온통청년 키가 있으면 건너뛴다", () => {
    expect(new CuratedSource({ ontongAvailable: true }).checkAvailability().available).toBe(false);
  });

  it("공고되지 않은 모집 날짜는 비어 있다", async () => {
    const drafts = await new CuratedSource({ ontongAvailable: false }).fetchPrograms({ fetchedAt: "2027-01-02T00:00:00Z" });
    expect(drafts.length).toBeGreaterThan(0);
    expect(drafts.every((d) => d.applicationStart === null && d.applicationEnd === null && d.announcementDate === null)).toBe(true);
  });

  it("키가 없으면 curated 출처로 정상 수집한다", async () => {
    const source = new CuratedSource({ ontongAvailable: false });
    expect(source.checkAvailability()).toEqual({ available: true });
    const drafts = await source.fetchPrograms({ fetchedAt: "2027-01-02T00:00:00Z" });
    expect(drafts.every((d) => d.sources[0]?.source === "curated" && d.url?.startsWith("https://"))).toBe(true);
  });
});
