import type { AdminAccount } from "../../domain/admin-account";
import { hashAdminPassword, RETIRED_DEV_ADMIN_PASSWORD, verifyAdminPassword } from "../../domain/password";
import type { AdminAccountRepository } from "../ports/admin-account-repository";

/** 최초 루트 관리자 계정. 컨테이너가 env 설정을 넣어 준다. */
export interface AdminBootstrapCredentials {
  loginId: string; // 루트 로그인 id
  password: string; // 평문. insert 직전에만 쓴다
}

/** 계정이 없으면 루트를 만들고, 개발 기본 비밀번호로 남은 계정은 새 비밀번호로 바꾼다. */
export async function ensureBootstrapAdmin(
  accounts: AdminAccountRepository,
  now: string,
  credentials: AdminBootstrapCredentials,
): Promise<void> {
  const loginId = credentials.loginId.trim();
  if (loginId.length < 2) throw new Error("부트스트랩 로그인 id 가 너무 짧습니다.");
  const nextHash = hashAdminPassword(credentials.password);
  if (accounts.count() === 0) {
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
    await accounts.insert(account, nextHash);
    return;
  }
  for (const account of await accounts.list()) {
    const hash = await accounts.findPasswordHash(account.loginId);
    if (hash && verifyAdminPassword(RETIRED_DEV_ADMIN_PASSWORD, hash)) {
      await accounts.updatePassword(account.loginId, nextHash, now);
    }
  }
}
