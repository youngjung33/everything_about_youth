import { describe, expect, it } from "vitest";
import { ADMIN_SYNC_SECTIONS, canOpenManualCollect } from "@/features/admin/domain/permissions";
import { MANUAL_COLLECT_TARGETS } from "@/features/admin/presentation/admin-manual-collect";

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
