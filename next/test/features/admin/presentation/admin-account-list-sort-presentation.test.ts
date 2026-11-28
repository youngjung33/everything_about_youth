import { describe, expect, it } from "vitest";
import { ApiError } from "@/common/presentation/api/errors";
import { parseAdminAccountListSort } from "@/features/admin/presentation/admin-account-list-sort";

describe("parseAdminAccountListSort", () => {
  it("잘못된 sort 필드면 BAD_REQUEST 를 던진다", () => {
    expect(() => parseAdminAccountListSort("email", "asc")).toThrow(ApiError);
    try {
      parseAdminAccountListSort("nope", "desc");
    } catch (e) {
      expect(e).toMatchObject({ code: "BAD_REQUEST" });
    }
  });

  it("order 가 asc|desc 가 아니면 BAD_REQUEST", () => {
    expect(() => parseAdminAccountListSort("loginId", "up")).toThrow(ApiError);
  });

  it("유효한 createdAt desc 를 파싱한다", () => {
    expect(parseAdminAccountListSort("createdAt", "desc")).toEqual({ field: "createdAt", order: "desc" });
  });

  it("빈 쿼리면 loginId asc 기본값", () => {
    expect(parseAdminAccountListSort(null, null)).toEqual({ field: "loginId", order: "asc" });
  });
});