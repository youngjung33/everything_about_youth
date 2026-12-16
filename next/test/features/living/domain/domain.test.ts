import { describe, expect, it } from "vitest";
import { inferProcedureTypeFromText } from "@/features/living/domain/enums";
import { createGuide, isSameGuide, mergeGuide } from "@/features/living/domain/identity";
import { getGuideStatus, type LivingGuideDraft } from "@/features/living/domain/guide";

const baseDraft = (over: Partial<LivingGuideDraft> = {}): LivingGuideDraft => ({
  title: "전입신고 안내",
  organization: "행정안전부",
  procedureTypeId: "move_in",
  tags: ["전입"],
  regions: [{ sido: "서울", sigungu: "마포구" }],
  applicationStart: "2026-10-01",
  applicationEnd: "2026-10-20",
  announcementDate: null,
  summary: null,
  checklistSteps: [{ order: 1, title: "서류", summary: "계약서", url: null }],
  url: "https://example.com/a",
  sources: [{ source: "curated", externalId: "move-in-1", url: null, raw: {}, fetchedAt: "2026-10-12T00:00:00Z" }],
  ...over,
});

describe("enums", () => {
  it("제목·키워드에서 procedureTypeId 를 추론한다", () => {
    expect(inferProcedureTypeFromText("전입신고")).toBe("move_in");
    expect(inferProcedureTypeFromText("확정일자")).toBe("lease");
    expect(inferProcedureTypeFromText("전기요금")).toBe("utilities");
  });
});

describe("guide status", () => {
  it("접수 상태를 계산한다", () => {
    const p = { applicationStart: "2026-10-10", applicationEnd: "2026-10-20" };
    expect(getGuideStatus(p, "2026-10-09")).toBe("upcoming");
    expect(getGuideStatus(p, "2026-10-15")).toBe("open");
    expect(getGuideStatus(p, "2026-10-21")).toBe("closed");
  });

  it("날짜가 없으면 open", () => {
    expect(getGuideStatus({ applicationStart: null, applicationEnd: null }, "2026-10-15")).toBe("open");
  });
});

describe("identity", () => {
  it("저장된 기관 첫 화면을 병합 후에도 남기면 실패한다", () => {
    const existing = {
      ...createGuide(baseDraft({ url: "https://example.com/a" })),
      url: "https://www.epost.go.kr/",
      checklistSteps: [{ order: 1, title: "등기", summary: "열람", url: "https://www.iros.go.kr" }],
    };
    const incoming = createGuide(
      baseDraft({
        url: null,
        checklistSteps: [
          { order: 1, title: "전기", summary: "명의", url: "https://www.kepco.co.kr" },
          { order: 2, title: "보증", summary: "반환", url: "https://www.khug.or.kr" },
        ],
      }),
    );
    const merged = mergeGuide(existing, incoming);
    expect(merged.url).toBeNull();
    expect(merged.checklistSteps.map((step) => step.url)).toEqual([null, null]);
  });

  it("기관 첫 화면을 안내 주소로 저장하면 실패한다", () => {
    const guide = createGuide(
      baseDraft({
        url: "https://www.seoul.go.kr",
        checklistSteps: [{ order: 1, title: "폐기물", summary: "배출", url: "https://www.epr.or.kr" }],
      }),
    );
    expect(guide.url).toBeNull();
    expect(guide.checklistSteps[0]!.url).toBeNull();
  });

  it("기존 홈페이지 step·안내 URL 을 유지하면 실패한다", () => {
    const existing = createGuide(
      baseDraft({
        url: "https://www.gov.kr",
        checklistSteps: [{ order: 1, title: "서류", summary: "계약서", url: "https://www.molit.go.kr" }],
      }),
    );
    const incoming = createGuide(
      baseDraft({
        url: "https://www.gov.kr/portal/service/serviceInfo/PTR000050333",
        checklistSteps: [
          {
            order: 1,
            title: "서류",
            summary: "계약서",
            url: "https://www.gov.kr/portal/service/serviceInfo/PTR000050334",
          },
        ],
      }),
    );
    const merged = mergeGuide(existing, incoming);
    expect(merged.url).toBe("https://www.gov.kr/portal/service/serviceInfo/PTR000050333");
    expect(merged.checklistSteps[0]!.url).toBe("https://www.gov.kr/portal/service/serviceInfo/PTR000050334");
  });

  it("정부24 서비스 경로는 유지한다", () => {
    const guide = createGuide(baseDraft({ url: "https://www.gov.kr/portal/service/serviceInfo/PTR000050333" }));
    expect(guide.url).toBe("https://www.gov.kr/portal/service/serviceInfo/PTR000050333");
  });

  it("id 는 l_ 로 시작한다", () => {
    const p = createGuide(baseDraft());
    expect(p.id.startsWith("l_")).toBe(true);
  });

  it("같은 소스·externalId 는 mergeKey/id 가 같다", () => {
    const a = createGuide(baseDraft());
    const b = createGuide(baseDraft({ title: "제목만 다른 동일 catalog" }));
    expect(a.id).toBe(b.id);
    expect(isSameGuide(a, b)).toBe(true);
  });

  it("병합 시 태그·지역·소스·checklistSteps 를 합친다", () => {
    const existing = createGuide(baseDraft({ tags: ["a"] }));
    const incoming = createGuide(
      baseDraft({
        tags: ["b"],
        regions: [{ sido: "경기", sigungu: null }],
        checklistSteps: [{ order: 1, title: "새 단계", summary: "본문", url: null }],
      }),
    );
    const merged = mergeGuide(existing, incoming);
    expect(merged.id).toBe(existing.id);
    expect(merged.tags.sort()).toEqual(["a", "b"]);
    expect(merged.regions).toHaveLength(2);
    expect(merged.checklistSteps[0]!.title).toBe("새 단계");
  });
});
