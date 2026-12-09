import { describe, expect, it } from "vitest";
import { parseSearchParams } from "@/features/jobs/presentation/search-params";

describe("parseSearchParams (jobs)", () => {
  it("알 수 없는 category·status 는 무시한다", () => {
    const parsed = parseSearchParams({ category: "bogus", status: "nope", page: "0" });
    expect(parsed.filters.hireTypeIds).toBeUndefined();
    expect(parsed.filters.statuses).toBeUndefined();
    expect(parsed.page).toBe(1);
  });

  it("알 수 없는 career·edu 값은 무시한다", () => {
    const parsed = parseSearchParams({ career: ["junior", "newcomer"], edu: "phd" });
    expect(parsed.filters.careerLevels).toEqual(["newcomer"]);
    expect(parsed.filters.educationLevels).toBeUndefined();
  });

  it("비정상 age·household 는 profile 에 넣지 않는다", () => {
    const parsed = parseSearchParams({ age: "abc", household: "99" });
    expect(parsed.profile.age).toBeUndefined();
    expect(parsed.profile.householdSize).toBeUndefined();
    expect(parsed.hasProfile).toBe(false);
  });

  it("유효한 필터·page 를 파싱한다", () => {
    const parsed = parseSearchParams({ category: "public_corp", page: "2", sort: "latest" });
    expect(parsed.filters.hireTypeIds).toEqual(["public_corp"]);
    expect(parsed.page).toBe(2);
    expect(parsed.sort).toBe("latest");
  });

  it("경력·학력 조건 필터를 파싱한다", () => {
    const parsed = parseSearchParams({ career: ["newcomer", "any"], edu: "any" });
    expect(parsed.filters.careerLevels).toEqual(["newcomer", "any"]);
    expect(parsed.filters.educationLevels).toEqual(["any"]);
  });
});
