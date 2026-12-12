import { apiPath } from "@/common/presentation/api/version";

/** 관리자 로그인·대시보드 */
export const ADMIN_BASE = "/admin";
/** 관리자 로그인 화면 */
export const ADMIN_LOGIN_PATH = `${ADMIN_BASE}/login`;
/** 관리자 계정 화면 */
export const ADMIN_ACCOUNTS_PATH = `${ADMIN_BASE}/accounts`;
/** 본인 비밀번호 변경 화면 */
export const ADMIN_PASSWORD_PATH = `${ADMIN_BASE}/password`;
/** 최고 관리자 수동 수집 */
export const ADMIN_COLLECT_PATH = `${ADMIN_BASE}/collect`;
/** 최고 관리자 서비스 켜기·끄기 */
export const ADMIN_FEATURES_PATH = `${ADMIN_BASE}/features`;

/**
 * 섹션별 수집 관리 화면. 관리자 모듈이 다른 섹션 파일을 import 하지 않도록 여기 모은다.
 * 섹션 `presentation/routes.ts` 의 `*_SYNC_ADMIN_PATH` 와 같아야 한다.
 */
export const ADMIN_SECTION_SYNC_ADMIN_PATHS = {
  housing: "/housing/admin/sync",
  benefits: "/benefits/admin/sync",
  finance: "/finance/admin/sync",
  jobs: "/jobs/admin/sync",
  living: "/living/admin/sync",
} as const;

/**
 * 섹션별 수집 API. 섹션 `*_SYNC_API_PATH` 와 같아야 한다.
 */
export const ADMIN_SECTION_SYNC_API_PATHS = {
  housing: apiPath("/housing/sync"),
  benefits: apiPath("/benefits/sync"),
  finance: apiPath("/finance/sync"),
  jobs: apiPath("/jobs/sync"),
  living: apiPath("/living/sync"),
} as const;

/** 관리자 JSON API */
export const ADMIN_API_LOGIN = apiPath("/admin/login");
/** 관리자 로그아웃 API */
export const ADMIN_API_LOGOUT = apiPath("/admin/logout");
/** 현재 관리자 세션 API */
export const ADMIN_API_ME = apiPath("/admin/me");
/** 본인 비밀번호 변경 API */
export const ADMIN_API_PASSWORD = apiPath("/admin/password");
/** 관리자 계정 API */
export const ADMIN_API_ACCOUNTS = apiPath("/admin/accounts");
/** 서비스 켜기·끄기 API */
export const ADMIN_API_FEATURES = apiPath("/admin/features");

/** 이 경로는 로그인 없이 접근 가능 */
export const ADMIN_PUBLIC_PATHS = [ADMIN_LOGIN_PATH] as const;

/** 관리자 로그인 후 접근 가능한 페이지 prefix */
export const ADMIN_PAGE_PREFIXES = [
  ADMIN_BASE,
  "/housing/admin",
  "/benefits/admin",
  "/finance/admin",
  "/jobs/admin",
  "/living/admin",
] as const;

/** 관리자 페이지 경로인지. 로그인 화면은 공개라서 제외한다. */
export function isAdminPagePath(pathname: string): boolean {
  if (pathname === ADMIN_LOGIN_PATH) return false;
  return ADMIN_PAGE_PREFIXES.some((p) => pathname === p || pathname.startsWith(`${p}/`));
}