import {
  AuthError,
  InvalidTokenError,
  type AuthClientStore,
  type AuthService,
  type SessionTokens,
  type TokenService,
} from "@/common/application/auth";
import { clientIdOf } from "./respond";
import { SSO_PROVIDER_IDS, type SsoProviderId } from "@/common/application/sso";
import { ApiError, type ErrorCode } from "./errors";
import type { ApiResult } from "./respond";
import { apiPath } from "./version";

/** 로그인 업체가 로그인 뒤에 돌아오는 서버 주소. 업체마다 하나씩 업체 콘솔에 등록한다. */
export function ssoCallbackPath(provider: SsoProviderId): string {
  return apiPath(`/auth/sso/callback/${provider}`);
}

/**
 * 세션을 얻는 입구(비회원 시작, 갱신, SSO 로그인). 토큰이 있을 수 없어서 토큰 없이 부를 수 있다.
 * 로그아웃과 회원 탈퇴는 여기에 없다. 세션이 있어야 하는 요청이다.
 */
export const AUTH_ENTRY_PATHS: readonly string[] = [
  apiPath("/auth/session"),
  apiPath("/auth/refresh"),
  apiPath("/auth/providers"),
  apiPath("/auth/sso/start"),
  apiPath("/auth/sso/exchange"),
  ...SSO_PROVIDER_IDS.map(ssoCallbackPath),
];

/** 앱이 가장 먼저 부르는 설정. 세션보다 먼저 확인할 수 있어야 해서 공개다. */
export const APP_CONFIG_PATH = apiPath("/app-config");

/** 생존·준비 상태. 인증·앱 최소 버전 검사에서 제외한다. */
export const HEALTH_PATH = apiPath("/health");

/**
 * 토큰 없이 부를 수 있는 API.
 *
 * 섹션별 `/sync` 는 여기에 두지 않았다. 앱용 API 가 아니라 운영자용 수집 트리거이고,
 * 관리자 쿠키(섹션별 수집 권한) 또는 `X-Operator-Token`(OPERATOR_TOKEN)으로 따로 검사한다. (README 의 "인증" 절 참고)
 */
export const PUBLIC_API_PATHS: readonly string[] = [...AUTH_ENTRY_PATHS, APP_CONFIG_PATH, HEALTH_PATH];

/** 앱 JWT 없이 부를 수 있는 운영자·관리자 API (라우트에서 별도 검사). */
export const OPERATOR_API_PATHS: readonly string[] = [
  apiPath("/housing/sync"),
  apiPath("/benefits/sync"),
  apiPath("/finance/sync"),
  apiPath("/jobs/sync"),
  apiPath("/living/sync"),
];

/** 브라우저 관리자 패널 전용 API (앱 JWT 대신 쿠키 세션). */
export const ADMIN_API_PREFIX = `${apiPath("/admin")}/`;

/** 관리자 로그인 API. 토큰 없이 부를 수 있고, 요청 제한은 IP 별로 짧게 건다. */
export const ADMIN_LOGIN_API_PATH = apiPath("/admin/login");

/** 관리자 쿠키 세션을 쓰는 API 인지. 앱 JWT 검사에서 제외한다. */
export function isAdminApiPath(pathname: string): boolean {
  return pathname === ADMIN_LOGIN_API_PATH || pathname.startsWith(ADMIN_API_PREFIX);
}

/** Authorization: Bearer … 헤더에서 토큰만 추출. */
export function extractBearerToken(header: string | null | undefined): string | null {
  if (!header) return null;
  const match = /^Bearer\s+(\S+)$/i.exec(header.trim());
  return match ? match[1] : null;
}

type AuthFailureCode = Extract<ErrorCode, "AUTH_REQUIRED" | "AUTH_TOKEN_EXPIRED" | "AUTH_TOKEN_INVALID">;

/** Bearer 검증 결과(성공 클레임 | 실패 사유). */
export type AuthorizationResult =
  | { ok: true; clientId: string | null }
  | { ok: false; code: AuthFailureCode; wwwAuthenticate: string };

function unauthorized(code: AuthFailureCode): AuthorizationResult {
  const detail = code === "AUTH_REQUIRED" ? "" : `, error="invalid_token"`;
  return { ok: false, code, wwwAuthenticate: `Bearer realm="api"${detail}` };
}

/**
 * 모든 `/api/v1/*` 요청의 입구 검사. gateway(proxy)가 이 함수 하나로 판단한다.
 * - OPTIONS(CORS 사전 요청)와 공개/운영자 경로는 통과
 * - 그 외에는 유효한 액세스 토큰(Bearer)이 있어야 하고, 없거나 만료/위조면 실패 코드를 돌려준다
 */
export async function authorizeApiRequest(
  req: { method: string; pathname: string; authorization: string | null },
  tokens: TokenService,
): Promise<AuthorizationResult> {
  if (req.method === "OPTIONS") return { ok: true, clientId: null };
  if (
    PUBLIC_API_PATHS.includes(req.pathname) ||
    OPERATOR_API_PATHS.includes(req.pathname) ||
    isAdminApiPath(req.pathname)
  ) {
    return { ok: true, clientId: null };
  }

  const token = extractBearerToken(req.authorization);
  if (!token) return unauthorized("AUTH_REQUIRED");

  try {
    const claims = await tokens.verify(token, "access");
    return { ok: true, clientId: claims.sub };
  } catch (e) {
    if (e instanceof InvalidTokenError && e.reason === "expired") return unauthorized("AUTH_TOKEN_EXPIRED");
    return unauthorized("AUTH_TOKEN_INVALID");
  }
}

/**
 * 로그인한 회원의 id. 비회원 세션이면 LOGIN_REQUIRED.
 * gateway 가 붙여 준 `x-client-id` 만 믿고, 그 세션이 회원에 묶여 있는지를 DB 에서 확인한다.
 */
export async function requireMemberUserId(request: Request, clients: AuthClientStore): Promise<string> {
  const clientId = clientIdOf(request);
  if (!clientId) throw new ApiError("AUTH_REQUIRED");
  const client = await clients.find(clientId);
  if (!client || client.revoked) throw new ApiError("AUTH_TOKEN_INVALID");
  if (!client.userId) throw new ApiError("LOGIN_REQUIRED");
  return client.userId;
}

/** GET /auth/session 응답. */
export interface SessionDto {
  tokenType: "Bearer"; // 토큰 타입
  accessToken: string; // 액세스 토큰
  accessExpiresIn: number; // 액세스 만료까지 초
  refreshToken: string; // 리프레시 토큰
  refreshExpiresIn: number; // 리프레시 만료까지 초
  member: boolean; // 회원 세션 여부
}

/** [SessionTokens] → API DTO. */
export function toDto(t: SessionTokens): SessionDto {
  return { ...t };
}

/** POST /api/v1/auth/session  — 처음 실행한 기기가 세션(토큰 쌍)을 받는다. */
export async function handleStartSession(auth: AuthService): Promise<ApiResult<SessionDto>> {
  return { status: 200, body: toDto(await auth.startSession()) };
}

/** POST /api/v1/auth/refresh  { refreshToken } — 액세스 토큰이 만료되면 새 토큰 쌍을 받는다. */
export async function handleRefresh(body: { refreshToken: string }, auth: AuthService): Promise<ApiResult<SessionDto>> {
  try {
    return { status: 200, body: toDto(await auth.refresh(body.refreshToken)) };
  } catch (e) {
    // 만료/위조/폐기/알 수 없는 기기는 같은 응답으로 돌려준다. (앱은 새 세션을 시작하면 된다)
    if (e instanceof InvalidTokenError || e instanceof AuthError) throw new ApiError("AUTH_REFRESH_INVALID");
    throw e;
  }
}

