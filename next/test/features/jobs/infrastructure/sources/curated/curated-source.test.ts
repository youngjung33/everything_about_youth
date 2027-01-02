import { describe, expect, it } from "vitest";
import { createJobPosting, mergeJobPosting } from "@/features/jobs/domain/identity";
import { CURATED_CATALOG, curatedDrafts } from "@/features/jobs/infrastructure/sources/curated/catalog";
import { CuratedSource } from "@/features/jobs/infrastructure/sources/curated/curated-source";

describe("CuratedSource", () => {
  it("공무원 채용 주소가 종료된 사이버국가고시센터이면 실패한다", () => {
    const gosi = CURATED_CATALOG.find((entry) => entry.slug === "gosi-go");
    expect(gosi?.url.includes("gosi.go.kr") || gosi?.url.includes("www.gosi.kr")).toBe(false);
    expect(gosi?.url).toBe("https://gongmuwon.gosi.kr/intro.do");
    const kwater = CURATED_CATALOG.find((entry) => entry.slug === "kwater-hire");
    expect(kwater?.url).toBe("https://kwater.recruit-zone.co.kr/");
  });

  it("채용 허브가 깨진 공식 주소를 가리키면 실패한다", () => {
    expect(CURATED_CATALOG.find((entry) => entry.slug === "kwater-hire")?.url).toBe("https://kwater.recruit-zone.co.kr/");
    expect(CURATED_CATALOG.find((entry) => entry.slug === "alio-public")?.url).toBe("https://job.alio.go.kr/recruit.do");
    expect(CURATED_CATALOG.find((entry) => entry.slug === "nps-hire")?.url).toBe(
      "https://www.nps.or.kr/pnsgdnc/hiregdnc/getOHAE0004M0List.do",
    );
    expect(CURATED_CATALOG.find((entry) => entry.slug === "work24-job-list")?.url).toBe(
      "https://www.work24.go.kr/wk/a/b/1200/retriveDtlEmpSrchList.do",
    );
  });

  it("catalog slug 가 중복되지 않는다", () => {
    const slugs = CURATED_CATALOG.map((e) => e.slug);
    expect(new Set(slugs).size).toBe(slugs.length);
  });

  it("checkAvailability 는 항상 사용 가능", () => {
    const source = new CuratedSource();
    expect(source.checkAvailability()).toEqual({ available: true });
  });

  it("fetchPostings 는 catalog 건수와 동일한 draft 를 반환", async () => {
    const fetchedAt = "2026-01-01T00:00:00.000Z";
    const drafts = await new CuratedSource().fetchPostings({ fetchedAt, signal: new AbortController().signal });
    expect(drafts).toHaveLength(CURATED_CATALOG.length);
    expect(drafts.every((d) => d.sources[0]?.source === "curated")).toBe(true);
    expect(drafts.every((d) => d.sources[0]?.fetchedAt === fetchedAt)).toBe(true);
  });

  it("다시 수집하면 curated 유형을 other 로 바꾼 것도 반영한다", () => {
    const draft = curatedDrafts("2027-01-02T00:00:00Z").find((d) => d.sources[0]?.externalId === "work24-job-list")!;
    const merged = mergeJobPosting(createJobPosting({ ...draft, hireTypeId: "new_grad" }), createJobPosting(draft));
    expect(merged.hireTypeId).toBe("other");
  });
});
