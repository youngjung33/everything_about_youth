import { describe, expect, it } from "vitest";
import { adminPermissionsOverrideSchema } from "@/features/admin/presentation/admin-permissions-override-zod";

describe("adminPermissionsOverrideSchema", () => {
  it("알 수 없는 dashboard 레벨이면 거절", () => {
    expect(adminPermissionsOverrideSchema.safeParse({ dashboard: "up" }).success).toBe(false);
  });

  it("등록되지 않은 sync 섹션 키면 거절", () => {
    expect(adminPermissionsOverrideSchema.safeParse({ sync: { bogus: { page: "edit" } } }).success).toBe(false);
  });

  it("accounts fields 에 알 수 없는 access면 거절", () => {
    expect(
      adminPermissionsOverrideSchema.safeParse({ accounts: { fields: { loginId: "write" } } }).success,
    ).toBe(false);
  });

  it("accounts fields 만 부분으로 허용", () => {
    const r = adminPermissionsOverrideSchema.safeParse({ accounts: { fields: { resetPassword: "edit" } } });
    expect(r.success).toBe(true);
  });

  it("null·undefined 를 허용", () => {
    expect(adminPermissionsOverrideSchema.safeParse(null).success).toBe(true);
    expect(adminPermissionsOverrideSchema.safeParse(undefined).success).toBe(true);
  });
});