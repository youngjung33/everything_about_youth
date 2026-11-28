import { describe, expect, it } from "vitest";
import {
  ADMIN_ACCOUNT_SORT_FIELDS,
  DEFAULT_ADMIN_ACCOUNT_LIST_SORT,
  tryParseAdminAccountListSort,
} from "@/features/admin/domain/admin-account-list-sort";

describe("admin account list sort", () => {
  it("알 수 없는 sort 필드면 null(파싱 실패)", () => {
    expect(tryParseAdminAccountListSort("email", "asc")).toBeNull();
  });

  it("order 가 asc|desc 가 아니면 null", () => {
    expect(tryParseAdminAccountListSort("loginId", "up")).toBeNull();
  });

  it("sort 없이 order 만 잘못되면 null", () => {
    expect(tryParseAdminAccountListSort(null, "sideways")).toBeNull();
  });

  it("등록된 sort 필드마다 asc 를 파싱한다", () => {
    for (const field of ADMIN_ACCOUNT_SORT_FIELDS) {
      expect(tryParseAdminAccountListSort(field, "asc")).toEqual({ field, order: "asc" });
    }
  });

  it("createdAt desc 를 파싱한다", () => {
    expect(tryParseAdminAccountListSort("createdAt", "desc")).toEqual({ field: "createdAt", order: "desc" });
  });

  it("빈 쿼리면 loginId asc 기본", () => {
    expect(tryParseAdminAccountListSort(null, null)).toEqual(DEFAULT_ADMIN_ACCOUNT_LIST_SORT);
  });
});