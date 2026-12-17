import { z } from "zod";
import { emptyToUndefined } from "./env";

const schema = z.object({
  JWT_SECRET: z.preprocess(emptyToUndefined, z.string().optional()),
  JWT_ISSUER: z.preprocess(emptyToUndefined, z.string().default("everything-about-youth")),
  JWT_AUDIENCE: z.preprocess(emptyToUndefined, z.string().default("everything-about-youth-app")),
  JWT_ACCESS_TTL_SEC: z.preprocess(emptyToUndefined, z.coerce.number().int().min(30).default(15 * 60)),
  JWT_REFRESH_TTL_SEC: z.preprocess(emptyToUndefined, z.coerce.number().int().min(60).default(30 * 24 * 60 * 60)),
});

/** JWT·세션 수명 설정. */
export interface AuthConfig {
  secret: string; // 비밀 키
  issuer: string; // 토큰 issuer
  audience: string; // 토큰 audience
  accessTtlSec: number; // 액세스 토큰 유효 시간(초)
  refreshTtlSec: number; // 리프레시 토큰 유효 시간(초)
}

/** JWT_SECRET 최소 길이. 개발·운영 모두 적용한다. */
export const MIN_SECRET_LENGTH = 32;

/** 저장소에 있던 개발용 서명 키. 어떤 환경에서도 다시 쓰지 않는다. */
export const RETIRED_DEV_JWT_SECRET = "dev-only-insecure-secret-do-not-use-in-production";

/**
 * 인증 설정. DB/수집 설정과 분리해서 인증을 쓰는 곳(API, proxy)만 읽는다.
 * 32자 미만이거나 폐기된 개발 키면 시작하지 않는다.
 */
export function loadAuthConfig(env: Record<string, string | undefined> = process.env): AuthConfig {
  const parsed = schema.parse(env);

  const secret = parsed.JWT_SECRET;
  if (!secret || secret === RETIRED_DEV_JWT_SECRET) {
    throw new Error(
      secret === RETIRED_DEV_JWT_SECRET
        ? "폐기된 개발용 JWT_SECRET 은 쓸 수 없습니다."
        : `JWT_SECRET 이 필요합니다. (${MIN_SECRET_LENGTH}자 이상, 예: openssl rand -base64 48)`,
    );
  }
  if (secret.length < MIN_SECRET_LENGTH) {
    throw new Error(`JWT_SECRET 은 ${MIN_SECRET_LENGTH}자 이상이어야 합니다.`);
  }

  return {
    secret,
    issuer: parsed.JWT_ISSUER,
    audience: parsed.JWT_AUDIENCE,
    accessTtlSec: parsed.JWT_ACCESS_TTL_SEC,
    refreshTtlSec: parsed.JWT_REFRESH_TTL_SEC,
  };
}


