import { describe, expect, it } from "vitest";
import { evaluateEligibility, FINANCE_UNJUDGED_NOTE } from "@/features/finance/domain/eligibility/evaluate";

const today = "2026-10-12";
const open = { applicationStart: "2026-10-01", applicationEnd: "2026-10-20", productTypeId: "jeonse_loan" as const, regions: [{ sido: "서울" as const, sigungu: null }] };

describe("판정에 넣지 않는 기준", () => {
  it("내 조건이 비어 있어도 빠지는 기준을 안내한다", () => {
    expect(evaluateEligibility(open, {}, today).notes.join(" ")).toContain(FINANCE_UNJUDGED_NOTE);
  });

  it("신청 가능이어도 빠지는 기준을 안내한다", () => {
    const notes = evaluateEligibility(
      open,
      { age: 28, householdSize: 1, monthlyIncomeWon: 3_000_000, isHomeless: true },
      today,
    ).notes.join(" ");
    expect(notes).toContain("LTV·DSR");
    expect(notes).toContain("납입횟수");
  });
});

describe("evaluateEligibility", () => {
  it("마감 정책은 ineligible", () => {
    const r = evaluateEligibility({ ...open, applicationEnd: "2026-10-01" }, { age: 25 }, today);
    expect(r.verdict).toBe("ineligible");
  });

  it("프로필 없으면 check", () => {
    expect(evaluateEligibility(open, {}, today).verdict).toBe("check");
  });

  it("연령 초과 시 ineligible", () => {
    const r = evaluateEligibility(open, { age: 45 }, today);
    expect(r.verdict).toBe("ineligible");
  });

  it("청년 연령·소득 충족 시 eligible", () => {
    const r = evaluateEligibility(open, { age: 28, householdSize: 1, monthlyIncomeWon: 3_000_000, isHomeless: true }, today);
    expect(r.verdict).toBe("eligible");
  });
});
