import { redirect } from "next/navigation";
import {
  type AdminPermissions,
  type AdminSyncSection,
  canOpenAccountsPage,
  canOpenDashboard,
  canOpenFeatureFlags,
  canOpenManualCollect,
  canOpenPasswordSelf,
  canOpenSyncPage,
  canTriggerSync,
  hasAnyAdminAccess,
  resolveAdminPermissions,
} from "../domain/permissions";
import type { AdminSessionView } from "../application/use-cases/verify-admin-session";
import { ADMIN_BASE, ADMIN_LOGIN_PATH } from "./routes";
import { getVerifiedAdminSession } from "./admin-auth";

/** 세션이 없거나 관리 영역 접근이 전혀 없으면 로그인으로 보낸다. */
export async function requireAdminSession(): Promise<AdminSessionView> {
  const session = await getVerifiedAdminSession();
  if (!session || !hasAnyAdminAccess(session.permissions)) redirect(ADMIN_LOGIN_PATH);
  return session;
}

/** 대시보드 권한이 없으면 관리자 홈으로 보낸다. */
export function guardDashboard(session: AdminSessionView): void {
  if (!canOpenDashboard(session.permissions)) redirect(ADMIN_BASE);
}

/** 계정 관리 권한이 없으면 관리자 홈으로 보낸다. */
export function guardAccountsPage(session: AdminSessionView): void {
  if (!canOpenAccountsPage(session.permissions)) redirect(ADMIN_BASE);
}

/** 본인 비밀번호 화면 권한이 없으면 관리자 홈으로 보낸다. */
export function guardPasswordSelf(session: AdminSessionView): void {
  if (!canOpenPasswordSelf(session.permissions)) redirect(ADMIN_BASE);
}

/** 해당 섹션 수집 화면 권한이 없으면 관리자 홈으로 보낸다. */
export function guardSyncPage(session: AdminSessionView, section: AdminSyncSection): void {
  if (!canOpenSyncPage(session.permissions, section)) redirect(ADMIN_BASE);
}

/** 최고 관리자가 아니면 수동 수집 화면을 열지 않는다. */
export function guardManualCollect(session: AdminSessionView): void {
  if (!canOpenManualCollect(session)) redirect(ADMIN_BASE);
}

/** 최고 관리자가 아니면 서비스 켜기 화면을 열지 않는다. */
export function guardFeatureFlags(session: AdminSessionView): void {
  if (!canOpenFeatureFlags(session)) redirect(ADMIN_BASE);
}

/** 수집 화면용 플래그 */
export function syncPageFlags(perms: AdminPermissions, section: AdminSyncSection): {
  canViewSources: boolean;
  canViewRuns: boolean;
  canTrigger: boolean;
} {
  const s = perms.sync[section];
  if (s.page === "none") {
    return { canViewSources: false, canViewRuns: false, canTrigger: false };
  }
  return {
    canViewSources: s.viewSources,
    canViewRuns: s.viewRuns,
    canTrigger: canTriggerSync(perms, section),
  };
}

/** API 목록 응답용 */
export function effectivePermissionsForAccount(
  role: AdminSessionView["role"],
  override: import("../domain/permissions").AdminPermissionsOverride | null,
  isRoot: boolean,
): AdminPermissions {
  return resolveAdminPermissions(role, override, isRoot);
}