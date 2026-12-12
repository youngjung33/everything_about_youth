import type { AdminAccount } from "../../domain/admin-account";
import { hashAdminPassword } from "../../domain/password";
import type { AdminAccountRepository } from "../ports/admin-account-repository";

/** 최초 루트 관리자 계정. 컨테이너가 env 설정을 넣어 준다. */
export interface AdminBootstrapCredentials {
  loginId: string; // 루트 로그인 id
  password: string; // 평문. insert 직전에만 쓴다
}

/** 최초 기동 시 계정이 없으면 루트 최고 관리자를 만든다. */
export async function ensureBootstrapAdmin(
  accounts: AdminAccountRepository,
  now: string,
  credentials: AdminBootstrapCredentials,
): Promise<void> {
  if (accounts.count() > 0) return;
  const loginId = credentials.loginId.trim();
  if (loginId.length < 2) throw new Error("부트스트랩 로그인 id 가 너무 짧습니다.");
  const account: AdminAccount = {
    loginId,
    role: "super",
    disabled: false,
    isRoot: true,
    permissionsOverride: null,
    createdAt: now,
    updatedAt: now,
    createdBy: null,
  };
  await accounts.insert(account, hashAdminPassword(credentials.password));
}
