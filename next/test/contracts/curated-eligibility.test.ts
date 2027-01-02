import { readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";
import { evaluateEligibility as benefits } from "@/features/benefits/domain/eligibility/evaluate";
import { CURATED_PROGRAM_RULES } from "@/features/benefits/domain/eligibility/rules";
import { evaluateEligibility as finance } from "@/features/finance/domain/eligibility/evaluate";
import { CURATED_PRODUCT_RULES } from "@/features/finance/domain/eligibility/rules";
import { evaluateEligibility as jobs } from "@/features/jobs/domain/eligibility/evaluate";
import { CURATED_HIRE_RULES } from "@/features/jobs/domain/eligibility/rules";
import { CURATED_CATALOG as benefitsCatalog } from "@/features/benefits/infrastructure/sources/curated/catalog";
import { CURATED_CATALOG as financeCatalog } from "@/features/finance/infrastructure/sources/curated/catalog";
import { CURATED_CATALOG as jobsCatalog } from "@/features/jobs/infrastructure/sources/curated/catalog";

type Case = { slug: string | null; type: string; profile: Record<string, unknown> & { monthlyIncomeMan?: number }; verdict: string };
const file = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../../../contracts/eligibility/curated-cases.json");
const cases = JSON.parse(readFileSync(file, "utf8")) as Record<"finance" | "jobs" | "benefits", Case[]>;
const today = "2027-01-02";

function judge(feature: keyof typeof cases, c: Case) {
  const { monthlyIncomeMan, ...rest } = c.profile;
  const profile = { ...rest, ...(monthlyIncomeMan === undefined ? {} : { monthlyIncomeWon: monthlyIncomeMan * 10_000 }) };
  const base = {
    applicationStart: null,
    applicationEnd: null,
    regions: [],
    sources: c.slug ? [{ source: "curated" as const, externalId: c.slug, url: null, raw: null, fetchedAt: "" }] : [],
  };
  if (feature === "finance") return finance({ ...base, productTypeId: c.type as never }, profile, today);
  if (feature === "jobs") return jobs({ ...base, hireTypeId: c.type as never }, profile, today);
  return benefits({ ...base, categoryId: c.type as never }, profile, today);
}

function mismatches(list: (c: Case) => boolean) {
  return (["finance", "jobs", "benefits"] as const).flatMap((f) =>
    cases[f].filter(list).filter((c) => judge(f, c).verdict !== c.verdict).map((c) => JSON.stringify(c)),
  );
}

describe("curated 항목별 자격 계약", () => {
  it("catalog 에 없는 slug 의 규칙이 있으면 실패한다", () => {
    const missing = (rules: object, catalog: { slug: string }[]) =>
      Object.keys(rules).filter((slug) => !catalog.some((e) => e.slug === slug));
    expect(missing(CURATED_PRODUCT_RULES, financeCatalog)).toEqual([]);
    expect(missing(CURATED_HIRE_RULES, jobsCatalog)).toEqual([]);
    expect(missing(CURATED_PROGRAM_RULES, benefitsCatalog)).toEqual([]);
  });

  it("다른 출처의 같은 외부 id 는 건너뛴다", () => {
    const r = finance(
      { productTypeId: "jeonse_loan", applicationStart: null, applicationEnd: null, regions: [], mergeKey: "ontong-finance:butimok-loan" },
      { age: 55 },
      today,
    );
    expect(r.verdict).toBe("ineligible");
  });

  it("상한 초과·경계 사례가 계약과 같다", () => {
    expect(mismatches((c) => c.verdict !== "eligible")).toEqual([]);
  });

  it("신청 가능 사례가 계약과 같다", () => {
    expect(mismatches((c) => c.verdict === "eligible")).toEqual([]);
  });

  it("mergeKey 만 있어도 상품별 규칙으로 판정한다", () => {
    const r = finance(
      { productTypeId: "housing_savings", applicationStart: null, applicationEnd: null, regions: [], mergeKey: "curated:cheongyak-savings" },
      { age: 55 },
      today,
    );
    expect(r.verdict).toBe("eligible");
  });
});
