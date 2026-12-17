import { RETIRED_DEV_ADMIN_PASSWORD, verifyAdminPassword } from "../../domain/password";
import type { AdminRole } from "../../domain/role";
import { AdminAuthError } from "../admin-errors";
import type { AdminAccountRepository } from "../ports/admin-account-repository";
import type { AdminSessionRepository } from "../ports/admin-session-repository";

/** 관리자 로그인 성공 결과. 쿠키에 심을 세션 정보다. */
export interface AdminLoginResult {
  sessionId: string; // 세션 id
  loginId: string; // 로그인한 계정 id
  role: AdminRole; // 등급
  expiresAt: string; // 만료 시각(ISO)
}

/** ID·비밀번호로 관리자 세션을 연다. */
export class LoginAdmin {
  constructor(
    private readonly accounts: AdminAccountRepository,
    private readonly sessions: AdminSessionRepository,
    private readonly newSessionId: () => string,
    private readonly sessionTtlMs: number,
  ) {}

  async execute(loginId: string, password: string, now: string, nowMs: number): Promise<AdminLoginResult> {
    const trimmed = loginId.trim();
    if (!trimmed || !password || password === RETIRED_DEV_ADMIN_PASSWORD) throw new AdminAuthError("invalid");

    const account = await this.accounts.findByLoginId(trimmed);
    if (!account) throw new AdminAuthError("invalid");
    if (account.disabled) throw new AdminAuthError("disabled");

    const hash = await this.accounts.findPasswordHash(trimmed);
    if (!hash || !verifyAdminPassword(password, hash)) throw new AdminAuthError("invalid");

    const sessionId = this.newSessionId();
    const expiresAt = new Date(nowMs + this.sessionTtlMs).toISOString();
    await this.sessions.create(sessionId, trimmed, expiresAt, now);

    return { sessionId, loginId: trimmed, role: account.role, expiresAt };
  }
}