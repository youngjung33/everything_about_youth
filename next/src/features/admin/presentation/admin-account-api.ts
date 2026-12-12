import type { AdminAccount } from "../domain/admin-account";
import { ADMIN_ROLE_LABELS } from "../domain/role";
import type { AdminPermissions, AdminPermissionsOverride } from "../domain/permissions";
import { resolveAdminPermissions } from "../domain/permissions";
import type { AdminSessionView } from "../application/use-cases/verify-admin-session";
import { adminDevDiagnosticsEnabled } from "./admin-dev-diagnostics";

/** GET /admin/accounts 항목 (클라이언트 노출). */
export interface AdminAccountApiItem {
  loginId: string; // 로그인 id
  role: AdminAccount["role"]; // 등급
  roleLabel: string; // 등급 한글 라벨
  disabled: boolean; // 비활성 여부
  isRoot: boolean; // 루트 계정 여부
  createdAt: string; // 생성 시각
  createdBy: string | null; // 만든 계정
  hasCustomPermissions?: boolean; // 권한 덮어쓰기 여부
  permissionsOverride?: AdminPermissionsOverride | null; // 권한 덮어쓰기
  effectivePermissions?: AdminPermissions; // 실제 적용 권한
}

/** 요청자 권한보다 많은 내부 정보는 빼서 반환한다. */
export function toAdminAccountApiItem(
  actor: AdminSessionView,
  account: AdminAccount,
  options: { verbose: boolean },
): AdminAccountApiItem {
  const verbose = options.verbose && adminDevDiagnosticsEnabled(actor);
  const permField = actor.permissions.accounts.fields.permissions;
  const base: AdminAccountApiItem = {
    loginId: account.loginId,
    role: account.role,
    roleLabel: ADMIN_ROLE_LABELS[account.role],
    disabled: account.disabled,
    isRoot: account.isRoot,
    createdAt: account.createdAt,
    createdBy: account.createdBy,
  };
  if (account.permissionsOverride && Object.keys(account.permissionsOverride).length > 0) {
    base.hasCustomPermissions = true;
  }
  if (permField === "none" && !verbose) return base;
  if (permField === "view") {
    return base;
  }
  if (permField === "edit" || verbose) {
    return {
      ...base,
      permissionsOverride: account.permissionsOverride,
      effectivePermissions: resolveAdminPermissions(account.role, account.permissionsOverride, account.isRoot),
    };
  }
  return base;
}