import { describe, expect, it } from "vitest";
import { safeAdminNextPath } from "@/features/admin/presentation/admin-login-next";

describe("safeAdminNextPath", () => {
  it("프로토콜 상대 경로는 기본 경로로 바꾼다", () => {
    expect(safeAdminNextPath("//evil.example")).toBe("/admin");
    expect(safeAdminNextPath("/\\evil.example")).toBe("/admin");
  });

  it("절대 URL·빈 값은 기본 경로로 바꾼다", () => {
    expect(safeAdminNextPath("https://evil.example")).toBe("/admin");
    expect(safeAdminNextPath("")).toBe("/admin");
    expect(safeAdminNextPath("admin")).toBe("/admin");
  });

  it("같은 사이트 상대 경로는 그대로 둔다", () => {
    expect(safeAdminNextPath("/admin")).toBe("/admin");
    expect(safeAdminNextPath("/housing/admin/sync")).toBe("/housing/admin/sync");
  });
});
