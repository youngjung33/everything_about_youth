import { describe, expect, it } from "vitest";
import { CURATED_CATALOG, curatedApplicationWindow } from "@/features/finance/infrastructure/sources/curated/catalog";
import { CuratedSource } from "@/features/finance/infrastructure/sources/curated/curated-source";

describe("CuratedSource", () => {
  it("청약·버팀목 안내가 한국주택금융공사 청약 경로를 가리키면 실패한다", () => {
    const bad = CURATED_CATALOG.filter(
      (entry) =>
        (entry.slug === "cheongyak-savings" ||
          entry.slug === "youth-cheongyak" ||
          entry.slug === "butimok-loan" ||
          entry.slug === "hf-youth-jeonse") &&
        (entry.organization === "한국주택금융공사" || entry.url.includes("hf.go.kr/ko/sub02")),
    );
    expect(bad.map((entry) => entry.slug)).toEqual([]);
  });

  it("주택금융 보증 안내가 옛 홈페이지로 가면 실패한다", () => {
    expect(CURATED_CATALOG.find((entry) => entry.slug === "hf-guarantee")?.url).toBe("https://bank.hf.go.kr/");
  });

  it("마감만 있거나 마감이 시작보다 이르면 거절한다", () => {
    expect(() => curatedApplicationWindow({ applicationEnd: "2026-12-31" })).toThrow(/시작이 없습니다/);
    expect(() =>
      curatedApplicationWindow({ applicationStart: "2026-12-31", applicationEnd: "2026-01-01" }),
    ).toThrow(/시작보다 이릅니다/);
  });

  it("요약에 마크다운이나 잘못된 세액공제 표현이 남으면 실패한다", () => {
    expect(CURATED_CATALOG.filter((e) => e.summary.includes("**"))).toEqual([]);
    const tax = CURATED_CATALOG.find((e) => e.slug === "income-tax-deduction")!;
    expect(tax.summary).not.toContain("세액");
    expect(tax.summary).toContain("300만원 한도에서 40%");
  });

  it("catalog slug 가 중복되지 않는다", () => {
    const slugs = CURATED_CATALOG.map((e) => e.slug);
    expect(new Set(slugs).size).toBe(slugs.length);
  });

  it("checkAvailability 는 항상 사용 가능", () => {
    const source = new CuratedSource();
    expect(source.checkAvailability()).toEqual({ available: true });
  });

  it("fetchSchemes 는 catalog 건수와 동일한 draft 를 반환", async () => {
    const fetchedAt = "2026-01-01T00:00:00.000Z";
    const drafts = await new CuratedSource().fetchSchemes({ fetchedAt, signal: new AbortController().signal });
    expect(drafts).toHaveLength(CURATED_CATALOG.length);
    expect(drafts.every((d) => d.sources[0]?.source === "curated")).toBe(true);
    expect(drafts.every((d) => d.sources[0]?.fetchedAt === fetchedAt)).toBe(true);
    const dream = drafts.find((d) => d.sources[0]?.externalId === "youth-cheongyak");
    expect(dream?.applicationStart).toBe("2024-02-21");
    expect(dream?.applicationEnd).toBeNull();
    expect(drafts.every((d) => d.applicationEnd === null)).toBe(true);
    const notStanding = drafts.filter((d) => !d.summary?.includes("마감일은 없습니다")).map((d) => d.sources[0]?.externalId);
    expect(notStanding).toEqual(["local-jeonse-support", "income-tax-deduction"]);
  });
});
