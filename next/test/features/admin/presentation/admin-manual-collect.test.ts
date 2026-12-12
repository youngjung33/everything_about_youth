import { describe, expect, it } from "vitest";
import { ADMIN_SYNC_SECTIONS, canOpenManualCollect } from "@/features/admin/domain/permissions";
import { collectSourceLines, formatCollectRun, latestCollectRun, MANUAL_COLLECT_TARGETS } from "@/features/admin/presentation/admin-manual-collect";

describe("수동 수집 권한", () => {
  it("조회·수집실행·관리자 등급은 수동 수집을 거절한다", () => {
    expect(canOpenManualCollect({ isRoot: false, role: "viewer" })).toBe(false);
    expect(canOpenManualCollect({ isRoot: false, role: "operator" })).toBe(false);
    expect(canOpenManualCollect({ isRoot: false, role: "admin" })).toBe(false);
  });

  it("루트이거나 최고 관리자면 수동 수집을 연다", () => {
    expect(canOpenManualCollect({ isRoot: true, role: "viewer" })).toBe(true);
    expect(canOpenManualCollect({ isRoot: false, role: "super" })).toBe(true);
  });
});

describe("수동 수집 마지막 실행", () => {
  it("끝난 실행이 없으면 이력을 거절한다", () => {
    expect(latestCollectRun([])).toEqual({ finishedAt: null, status: null, fetched: null, error: null });
    expect(latestCollectRun([{ finishedAt: null, status: "running", fetchedCount: 0 }])).toEqual({
      finishedAt: null,
      status: null,
      fetched: null,
      error: null,
    });
    expect(formatCollectRun(latestCollectRun([]))).toBe("아직 수집 이력이 없습니다.");
  });

  it("실패 이유가 비어 있으면 오류 문장을 붙이지 않는다", () => {
    const run = latestCollectRun([
      { finishedAt: "2026-12-03T00:00:00.000Z", status: "failed", fetchedCount: 1, error: "  " },
    ]);
    expect(run.error).toBeNull();
    expect(formatCollectRun(run)).not.toMatch(/·\s*$/);
  });

  it("실패 이유를 마지막 실행 문장에 붙인다", () => {
    const run = latestCollectRun([
      { finishedAt: "2026-12-02T00:00:00.000Z", status: "success", fetchedCount: 3, error: null },
      { finishedAt: "2026-12-04T00:00:00.000Z", status: "failed", fetchedCount: 0, error: "인증키가 없습니다." },
    ]);
    expect(run.error).toBe("인증키가 없습니다.");
    expect(formatCollectRun(run)).toContain("인증키가 없습니다.");
  });

  it("종료 시각이 가장 늦은 실행을 고른다", () => {
    const run = latestCollectRun([
      { finishedAt: "2026-12-01T00:00:00.000Z", status: "failed", fetchedCount: 1 },
      { finishedAt: "2026-12-03T00:00:00.000Z", status: "success", fetchedCount: 4 },
    ]);
    expect(run).toEqual({ finishedAt: "2026-12-03T00:00:00.000Z", status: "success", fetched: 4, error: null });
    expect(formatCollectRun(run)).toContain("success");
    expect(formatCollectRun(run)).toContain("4건");
  });
});

describe("소스별 마지막 실행", () => {
  it("끝난 실행이 없으면 소스 이력을 거절한다", () => {
    expect(collectSourceLines({}, [])).toEqual([]);
    expect(
      collectSourceLines({ lh: "LH 분양임대공고" }, [{ source: "lh", finishedAt: null, status: "running", fetchedCount: 0 }]),
    ).toEqual([]);
  });

  it("소스 id 가 없으면 줄을 거절한다", () => {
    expect(
      collectSourceLines({ lh: "LH 분양임대공고" }, [
        { finishedAt: "2026-12-04T00:00:00.000Z", status: "success", fetchedCount: 1 },
      ]),
    ).toEqual([]);
  });

  it("등록되지 않은 소스 이름은 id 로 남긴다", () => {
    const lines = collectSourceLines({ work24: "고용24 채용" }, [
      { source: "mystery", finishedAt: "2026-12-04T00:00:00.000Z", status: "failed", fetchedCount: 0, error: "끊김" },
    ]);
    expect(lines[0]?.label).toBe("mystery");
    expect(lines[0]?.line).toContain("끊김");
  });

  it("성공한 소스가 건너뛴 소스의 실패 이유를 지우지 않는다", () => {
    const lines = collectSourceLines({ curated: "큐레이션 catalog", work24: "고용24 채용" }, [
      { source: "curated", finishedAt: "2026-12-05T00:00:00.000Z", status: "success", fetchedCount: 4, error: null },
      {
        source: "work24",
        finishedAt: "2026-12-04T00:00:00.000Z",
        status: "skipped",
        fetchedCount: 0,
        error: "JOBS_WORK24_API_KEY 가 설정되지 않았습니다.",
      },
    ]);
    expect(lines).toHaveLength(2);
    expect(lines.map((line) => line.line).join("\n")).toContain("JOBS_WORK24_API_KEY");
  });

  it("고용24 이름을 마지막 실행에 붙인다", () => {
    const lines = collectSourceLines({ work24: "고용24 채용" }, [
      { source: "work24", finishedAt: "2026-12-04T00:00:00.000Z", status: "success", fetchedCount: 2 },
    ]);
    expect(lines[0]?.label).toBe("고용24 채용");
    expect(lines[0]?.line).toContain("2건");
  });
});

describe("수동 수집 대상", () => {
  it("섹션이 비거나 API 경로가 없으면 거절한다", () => {
    expect(MANUAL_COLLECT_TARGETS.length).toBe(ADMIN_SYNC_SECTIONS.length);
    for (const target of MANUAL_COLLECT_TARGETS) {
      expect(target.apiPath.startsWith("/api/")).toBe(true);
      expect(target.detailPath.length).toBeGreaterThan(0);
      expect(target.label.length).toBeGreaterThan(0);
    }
  });

  it("다섯 섹션을 임대주택부터 생활까지 연다", () => {
    expect(MANUAL_COLLECT_TARGETS.map((t) => t.id)).toEqual([...ADMIN_SYNC_SECTIONS]);
  });
});
