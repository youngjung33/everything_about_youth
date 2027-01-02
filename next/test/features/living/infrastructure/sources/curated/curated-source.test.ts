import { describe, expect, it } from "vitest";
import { CURATED_CATALOG } from "@/features/living/infrastructure/sources/curated/catalog";
import { CuratedSource } from "@/features/living/infrastructure/sources/curated/curated-source";

const HOMEPAGE_ONLY = /^https?:\/\/(www\.)?(gov|molit|120|epost|seoul)\.go\.kr\/?$/i;

const WRONG_PTR = /PTR00005033[3-6]/;

describe("CuratedSource", () => {
  it("다른 민원 코드의 정부24 주소가 catalog 에 남아 있으면 실패한다", () => {
    const bad: string[] = [];
    for (const entry of CURATED_CATALOG) {
      if (entry.url && WRONG_PTR.test(entry.url)) bad.push(`${entry.slug} url ${entry.url}`);
      for (const step of entry.steps) {
        if (step.url && WRONG_PTR.test(step.url)) bad.push(`${entry.slug} step ${step.title} ${step.url}`);
      }
    }
    expect(bad).toEqual([]);
  });

  it("기관 첫 화면만 가리키는 catalog URL 이 남아 있으면 실패한다", () => {
    const bad: string[] = [];
    for (const entry of CURATED_CATALOG) {
      if (entry.url && HOMEPAGE_ONLY.test(entry.url)) bad.push(`${entry.slug} url ${entry.url}`);
      for (const step of entry.steps) {
        if (step.url && HOMEPAGE_ONLY.test(step.url)) bad.push(`${entry.slug} step ${step.title} ${step.url}`);
      }
    }
    expect(bad).toEqual([]);
  });

  it("잘못된 절차 안내나 마크다운이 남으면 실패한다", () => {
    const text = JSON.stringify(CURATED_CATALOG);
    for (const wrong of ["**", "임대인과 협의", "전출 후 14일", "등기·택배 별도", "임대인 동의(필요 시)"]) {
      expect(text).not.toContain(wrong);
    }
    expect(CURATED_CATALOG.find((e) => e.slug === "move-out-report")?.summary).toContain("별도의 전출신고가 없습니다");
  });

  it("catalog slug 가 중복되지 않는다", () => {
    const slugs = CURATED_CATALOG.map((e) => e.slug);
    expect(new Set(slugs).size).toBe(slugs.length);
  });

  it("checkAvailability 는 항상 사용 가능", () => {
    const source = new CuratedSource();
    expect(source.checkAvailability()).toEqual({ available: true });
  });

  it("fetchGuides 는 catalog 건수와 동일한 draft 를 반환", async () => {
    const fetchedAt = "2026-01-01T00:00:00.000Z";
    const drafts = await new CuratedSource().fetchGuides({ fetchedAt, signal: new AbortController().signal });
    expect(drafts).toHaveLength(CURATED_CATALOG.length);
    expect(drafts.every((d) => d.sources[0]?.source === "curated")).toBe(true);
    expect(drafts.every((d) => d.sources[0]?.fetchedAt === fetchedAt)).toBe(true);
  });
});
