import { describe, expect, it } from "vitest";
import { evaluateEligibility, JOBS_UNJUDGED_NOTE } from "@/features/jobs/domain/eligibility/evaluate";

const today = "2026-10-12";
const open = {
  applicationStart: "2026-10-01",
  applicationEnd: "2026-10-20",
  hireTypeId: "public_corp" as const,
  regions: [{ sido: "서울" as const, sigungu: null }],
};

describe("판정에 넣지 않는 기준", () => {
  it("내 조건이 비어 있어도 빠지는 기준을 안내한다", () => {
    expect(evaluateEligibility(open, {}, today).notes.join(" ")).toContain(JOBS_UNJUDGED_NOTE);
  });

  it("신청 가능이어도 빠지는 기준을 안내한다", () => {
    const notes = evaluateEligibility(open, { age: 28, residenceSido: "서울" }, today).notes.join(" ");
    expect(notes).toContain("학력");
    expect(notes).toContain("전형 일정");
  });
});

describe("evaluateEligibility", () => {
  it("마감 공고는 ineligible", () => {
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

  it("청년 연령이면 eligible", () => {
    const r = evaluateEligibility(open, { age: 28, residenceSido: "서울" }, today);
    expect(r.verdict).toBe("eligible");
  });
});
