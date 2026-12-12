import { describe, expect, it } from "vitest";
import {
  ADMIN_LOGIN_PATH,
  ADMIN_SECTION_SYNC_ADMIN_PATHS,
  ADMIN_SECTION_SYNC_API_PATHS,
  isAdminPagePath,
} from "@/features/admin/presentation/routes";
import { BENEFITS_SYNC_ADMIN_PATH, BENEFITS_SYNC_API_PATH } from "@/features/benefits/presentation/routes";
import { FINANCE_SYNC_ADMIN_PATH, FINANCE_SYNC_API_PATH } from "@/features/finance/presentation/routes";
import { HOUSING_SYNC_ADMIN_PATH, HOUSING_SYNC_API_PATH } from "@/features/housing/presentation/routes";
import { JOBS_SYNC_ADMIN_PATH, JOBS_SYNC_API_PATH } from "@/features/jobs/presentation/routes";
import { LIVING_SYNC_ADMIN_PATH, LIVING_SYNC_API_PATH } from "@/features/living/presentation/routes";

describe("관리자 섹션 수집 경로", () => {
  it("섹션 라우트와 어긋나면 거절한다", () => {
    expect(ADMIN_SECTION_SYNC_ADMIN_PATHS.housing).toBe(HOUSING_SYNC_ADMIN_PATH);
    expect(ADMIN_SECTION_SYNC_ADMIN_PATHS.benefits).toBe(BENEFITS_SYNC_ADMIN_PATH);
    expect(ADMIN_SECTION_SYNC_ADMIN_PATHS.finance).toBe(FINANCE_SYNC_ADMIN_PATH);
    expect(ADMIN_SECTION_SYNC_ADMIN_PATHS.jobs).toBe(JOBS_SYNC_ADMIN_PATH);
    expect(ADMIN_SECTION_SYNC_ADMIN_PATHS.living).toBe(LIVING_SYNC_ADMIN_PATH);
    expect(ADMIN_SECTION_SYNC_API_PATHS.housing).toBe(HOUSING_SYNC_API_PATH);
    expect(ADMIN_SECTION_SYNC_API_PATHS.benefits).toBe(BENEFITS_SYNC_API_PATH);
    expect(ADMIN_SECTION_SYNC_API_PATHS.finance).toBe(FINANCE_SYNC_API_PATH);
    expect(ADMIN_SECTION_SYNC_API_PATHS.jobs).toBe(JOBS_SYNC_API_PATH);
    expect(ADMIN_SECTION_SYNC_API_PATHS.living).toBe(LIVING_SYNC_API_PATH);
  });
});

describe("isAdminPagePath", () => {
  it("비관리자 경로는 false", () => {
    expect(isAdminPagePath("/housing")).toBe(false);
    expect(isAdminPagePath("/api/v1/admin/login")).toBe(false);
    expect(isAdminPagePath("/")).toBe(false);
  });

  it("로그인 경로는 관리자 보호 대상이 아니다", () => {
    expect(isAdminPagePath(ADMIN_LOGIN_PATH)).toBe(false);
  });

  it("admin 이름만 포함된 일반 경로는 false(오인 방지)", () => {
    expect(isAdminPagePath("/benefits/administer")).toBe(false);
  });

  it("관리자·섹션 admin prefix 를 인식한다", () => {
    expect(isAdminPagePath("/admin")).toBe(true);
    expect(isAdminPagePath("/admin/accounts")).toBe(true);
    expect(isAdminPagePath("/housing/admin/sync")).toBe(true);
    expect(isAdminPagePath("/living/admin/sync")).toBe(true);
  });
});