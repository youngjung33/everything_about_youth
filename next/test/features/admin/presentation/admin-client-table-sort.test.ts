import { describe, expect, it } from "vitest";
import { cycleAdminTableTriSort } from "@/features/admin/presentation/admin-table-sort-cycle";
import { sortAdminClientTableRows } from "@/features/admin/presentation/admin-client-table-sort";

type Row = { id: number; label: string; ok: boolean };

const rows: Row[] = [
  { id: 1, label: "b", ok: false },
  { id: 3, label: "a", ok: true },
  { id: 2, label: "a", ok: false },
];

const compare = (row: Row, key: keyof Row): string | number | boolean => row[key];

describe("admin client table sort", () => {
  it("비활성 정렬이면 원본 행 순서를 유지한다", () => {
    const out = sortAdminClientTableRows(rows, { active: false }, compare);
    expect(out.map((r) => r.id)).toEqual([1, 3, 2]);
  });

  it("빈 rows 면 빈 배열", () => {
    const out = sortAdminClientTableRows([], { active: true, key: "id", order: "asc" }, compare);
    expect(out).toEqual([]);
  });

  it("동일 문자열 값이면 상대 순서가 바뀌지 않는다", () => {
    const out = sortAdminClientTableRows(rows, { active: true, key: "label", order: "asc" }, compare);
    expect(out.filter((r) => r.label === "a").map((r) => r.id)).toEqual([3, 2]);
  });

  it("3회 클릭 사이클 후 비활성이면 다시 원본 순서", () => {
    const first = () => "desc" as const;
    let state = cycleAdminTableTriSort({ active: false }, "id", first);
    state = cycleAdminTableTriSort(state, "id", first);
    state = cycleAdminTableTriSort(state, "id", first);
    expect(state).toEqual({ active: false });
    expect(sortAdminClientTableRows(rows, state, compare).map((r) => r.id)).toEqual([1, 3, 2]);
  });

  it("숫자 id 내림차순 정렬 성공", () => {
    const sorted = sortAdminClientTableRows(rows, { active: true, key: "id", order: "desc" }, compare);
    expect(sorted.map((r) => r.id)).toEqual([3, 2, 1]);
  });

  it("boolean 내림차순이면 true 가 앞", () => {
    const sorted = sortAdminClientTableRows(rows, { active: true, key: "ok", order: "desc" }, compare);
    expect(sorted[0]?.ok).toBe(true);
  });
});