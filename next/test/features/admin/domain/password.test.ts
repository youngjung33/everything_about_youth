import { describe, expect, it } from "vitest";
import { hashAdminPassword, RETIRED_DEV_ADMIN_PASSWORD, verifyAdminPassword, WeakPasswordError } from "@/features/admin/domain/password";

describe("hashAdminPassword", () => {
  it("개발 기본 비밀번호는 거절한다", () => {
    expect(() => hashAdminPassword(RETIRED_DEV_ADMIN_PASSWORD)).toThrow(WeakPasswordError);
  });

  it("짧은 비밀번호는 거절한다", () => {
    expect(() => hashAdminPassword("12345")).toThrow(WeakPasswordError);
  });

  it("해시와 검증이 맞는다", () => {
    const enc = hashAdminPassword("secret12");
    expect(verifyAdminPassword("secret12", enc)).toBe(true);
    expect(verifyAdminPassword("wrong", enc)).toBe(false);
  });
});