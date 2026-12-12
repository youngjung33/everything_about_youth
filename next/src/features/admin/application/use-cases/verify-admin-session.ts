import {
  type AdminPermissions,
  resolveAdminPermissions,
} from "../../domain/permissions";
import type { AdminRole } from "../../domain/role";
import { AdminSessionError } from "../admin-errors";
import type { AdminAccountRepository } from "../ports/admin-account-repository";
import type { AdminSessionRepository } from "../ports/admin-session-repository";

/** 검증된 관리자 세션. 화면·API 가 권한 판단에 쓴다. */
export interface AdminSessionView {
  sessionId: string; // 세션 id
  loginId: string; // 계정 id
  role: AdminRole; // 등급
  isRoot: boolean; // 루트 계정 여부
  permissions: AdminPermissions; // 실제 적용 권한
}

/** DB 에 살아 있는 관리자 세션인지 확인한다. */
export class VerifyAdminSession {
  constructor(
    private readonly accounts: AdminAccountRepository,
    private readonly sessions: AdminSessionRepository,
  ) {}

  async execute(sessionId: string, now: string): Promise<AdminSessionView> {
    if (!sessionId) throw new AdminSessionError("missing");
    const row = await this.sessions.findActive(sessionId, now);
    if (!row) throw new AdminSessionError("expired");
    const account = await this.accounts.findByLoginId(row.loginId);
    if (!account || account.disabled) throw new AdminSessionError("revoked");
    const permissions = resolveAdminPermissions(account.role, account.permissionsOverride, account.isRoot);
    return {
      sessionId,
      loginId: account.loginId,
      role: account.role,
      isRoot: account.isRoot,
      permissions,
    };
  }
}