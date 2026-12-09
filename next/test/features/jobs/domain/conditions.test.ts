import { describe, expect, it } from "vitest";
import {
  acceptsNewcomer,
  formatPayLabel,
  parseCareerLevel,
  parseEducationLevel,
} from "@/features/jobs/domain/conditions";
import { createJobPosting, mergeJobPosting } from "@/features/jobs/domain/identity";
import type { JobPostingDraft } from "@/features/jobs/domain/job-posting";
import { mapWork24Wanted } from "@/features/jobs/infrastructure/sources/work24/work24-mapper";

const draft = (over: Partial<JobPostingDraft> = {}): JobPostingDraft => ({
  title: "신입 채용",
  organization: "기관",
  hireTypeId: "new_grad",
  tags: [],
  regions: [],
  applicationStart: null,
  applicationEnd: null,
  announcementDate: null,
  summary: null,
  url: null,
  sources: [{ source: "work24", externalId: "K1", url: null, raw: null, fetchedAt: "2026-12-01T00:00:00Z" }],
  ...over,
});

describe("채용 조건 정규화", () => {
  it("비어 있거나 알 수 없는 경력·학력 문구는 null 이다", () => {
    expect(parseCareerLevel(null)).toBeNull();
    expect(parseCareerLevel("  ")).toBeNull();
    expect(parseCareerLevel("협의")).toBeNull();
    expect(parseEducationLevel(undefined)).toBeNull();
    expect(parseEducationLevel("기타")).toBeNull();
  });

  it("금액이 비어 있으면 급여 문구를 만들지 않는다", () => {
    expect(formatPayLabel("연봉", null)).toBeNull();
    expect(formatPayLabel("연봉", "  ")).toBeNull();
  });

  it("경력 조건이 없는 공고는 신입 가능으로 치지 않는다", () => {
    expect(acceptsNewcomer(null)).toBe(false);
    expect(acceptsNewcomer(undefined)).toBe(false);
    expect(acceptsNewcomer("experienced")).toBe(false);
  });

  it("고용24 경력 문구를 신입·경력·무관으로 나눈다", () => {
    expect(parseCareerLevel("신입")).toBe("newcomer");
    expect(parseCareerLevel("경력(2년 이상)")).toBe("experienced");
    expect(parseCareerLevel("신입 또는 경력")).toBe("any");
    expect(parseCareerLevel("관계없음")).toBe("any");
    expect(acceptsNewcomer("newcomer")).toBe(true);
    expect(acceptsNewcomer("any")).toBe(true);
  });

  it("고용24 최소 학력 문구를 단계로 나눈다", () => {
    expect(parseEducationLevel("학력무관")).toBe("any");
    expect(parseEducationLevel("고졸")).toBe("high_school");
    expect(parseEducationLevel("중졸이하")).toBe("high_school");
    expect(parseEducationLevel("대졸(2~3년)")).toBe("college");
    expect(parseEducationLevel("대졸(4년)")).toBe("university");
    expect(parseEducationLevel("석사")).toBe("graduate");
  });

  it("급여 형태와 금액을 한 줄로 합치고 형태가 겹치면 한 번만 쓴다", () => {
    expect(formatPayLabel("연봉", "3000만원")).toBe("연봉 3000만원");
    expect(formatPayLabel(null, "3000만원")).toBe("3000만원");
    expect(formatPayLabel("월급", "월급 250만원")).toBe("월급 250만원");
  });
});

describe("고용24 조건 매핑", () => {
  it("조건 칸이 비어 있으면 null 로 둔다", () => {
    const mapped = mapWork24Wanted({ wantedAuthNo: "K1", title: "채용" }, "2026-12-01T00:00:00Z")!;
    expect(mapped.careerLevel).toBeNull();
    expect(mapped.educationLevel).toBeNull();
    expect(mapped.payLabel).toBeNull();
  });

  it("새로 받은 공고에 조건이 비어 있으면 기존 조건을 유지한다", () => {
    const existing = createJobPosting(draft({ careerLevel: "newcomer", educationLevel: "any", payLabel: "연봉 3000만원" }));
    const merged = mergeJobPosting(existing, createJobPosting(draft()));
    expect(merged.careerLevel).toBe("newcomer");
    expect(merged.educationLevel).toBe("any");
    expect(merged.payLabel).toBe("연봉 3000만원");
  });

  it("경력·최소 학력·급여를 공고에 옮긴다", () => {
    const mapped = mapWork24Wanted(
      { wantedAuthNo: "K1", title: "채용", career: "관계없음", minEdubg: "대졸(4년)", maxEdubg: "석사", salTpNm: "월급", sal: "250만원" },
      "2026-12-01T00:00:00Z",
    )!;
    expect(mapped.careerLevel).toBe("any");
    expect(mapped.educationLevel).toBe("university");
    expect(mapped.payLabel).toBe("월급 250만원");
  });

  it("새로 받은 공고의 조건이 기존 조건을 덮는다", () => {
    const existing = createJobPosting(draft({ careerLevel: "experienced", payLabel: "연봉 3000만원" }));
    const merged = mergeJobPosting(existing, createJobPosting(draft({ careerLevel: "newcomer", payLabel: "연봉 3200만원" })));
    expect(merged.careerLevel).toBe("newcomer");
    expect(merged.payLabel).toBe("연봉 3200만원");
  });
});
