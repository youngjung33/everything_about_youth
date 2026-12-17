import { z } from "zod";
import { emptyToUndefined } from "@/common/infrastructure/config/env";
import { RETIRED_DEV_ADMIN_PASSWORD, WeakPasswordError, hashAdminPassword } from "@/features/admin/domain/password";

const schema = z.object({
  ADMIN_BOOTSTRAP_LOGIN_ID: z.preprocess(emptyToUndefined, z.string().trim().min(2).default("ADMIN")),
  ADMIN_BOOTSTRAP_PASSWORD: z.preprocess(emptyToUndefined, z.string().min(6).optional()),
});

/** 최초 관리자(bootstrap) 계정 env */
export interface AdminBootstrapConfig {
  loginId: string; // 로그인 id
  password: string; // 평문(부트스트랩 insert 직전만 사용)
}

/**
 * 루트 관리자 비밀번호. 없거나 폐기된 개발 기본값이면 시작하지 않는다.
 * `npm run dev` 가 .env.local 에 없는 값을 만들어 둔다.
 */
export function loadAdminBootstrapConfig(env: Record<string, string | undefined> = process.env): AdminBootstrapConfig {
  const parsed = schema.parse(env);
  const password = parsed.ADMIN_BOOTSTRAP_PASSWORD;
  if (!password || password === RETIRED_DEV_ADMIN_PASSWORD) {
    throw new Error("ADMIN_BOOTSTRAP_PASSWORD 가 필요합니다. 개발 기본 비밀번호는 쓸 수 없습니다.");
  }
  try {
    hashAdminPassword(password);
  } catch (e) {
    if (e instanceof WeakPasswordError) throw new Error("ADMIN_BOOTSTRAP_PASSWORD 가 너무 짧습니다.");
    throw e;
  }
  return { loginId: parsed.ADMIN_BOOTSTRAP_LOGIN_ID, password };
}
