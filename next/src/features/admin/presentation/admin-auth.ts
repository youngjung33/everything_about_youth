import { cookies } from "next/headers";
import { ApiError } from "@/common/presentation/api/errors";
import { canAdminPermission, type AdminAction, type AdminRole } from "../domain/role";
import type { AdminSyncSection } from "../domain/permissions";
import { adminJwtConfig, getAdminContainer } from "../admin-container";
import { getCommonContainer } from "@/common/common-container";
import type { AdminSessionView } from "../application/use-cases/verify-admin-session";
import { isAdminDomainError } from "../application/admin-errors";
import { ADMIN_SESSION_COOKIE, parseAdminSessionCookie, readAdminSessionCookie } from "./admin-session-cookie";

async function cookiePayload(): Promise<{ sid: string; loginId: string; role: AdminRole } | null> {
  const jar = await cookies();
  const token = jar.get(ADMIN_SESSION_COOKIE)?.value;
  const { secret, issuer, audience } = adminJwtConfig();
  return parseAdminSessionCookie(token, secret, issuer, audience);
}

/** RSC·서버 액션: 관리자 세션( DB 검증 포함). 없으면 null */
export async function getVerifiedAdminSession(): Promise<AdminSessionView | null> {
  const payload = await cookiePayload();
  if (!payload) return null;
  const container = getAdminContainer();
  try {
    return await container.verifySession.execute(payload.sid, getCommonContainer().clock.now().toISOString());
  } catch {
    return null;
  }
}

/** API: 요청 쿠키로 관리자 세션을 확인한다. 없으면 ADMIN_AUTH_REQUIRED. */
export async function requireAdminSessionApi(request: Request): Promise<AdminSessionView> {
  const token = readAdminSessionCookie(request.headers.get("cookie"));
  const { secret, issuer, audience } = adminJwtConfig();
  const payload = await parseAdminSessionCookie(token, secret, issuer, audience);
  if (!payload) throw new ApiError("ADMIN_AUTH_REQUIRED");
  try {
    return await getAdminContainer().verifySession.execute(
      payload.sid,
      getCommonContainer().clock.now().toISOString(),
    );
  } catch (e) {
    if (isAdminDomainError(e, "AdminSessionError", ["missing", "expired", "revoked"])) {
      throw new ApiError("ADMIN_AUTH_REQUIRED");
    }
    throw e;
  }
}

/** API: 관리자 세션·권한 확인. 실패 시 ApiError */
export async function requireAdminApi(
  request: Request,
  action: AdminAction,
  ctx?: { section?: AdminSyncSection },
): Promise<AdminSessionView> {
  const session = await requireAdminSessionApi(request);
  if (!canAdminPermission(session.permissions, action, ctx)) throw new ApiError("FORBIDDEN");
  return session;
}

/** 로그인 API 오류 매핑 */
export function mapAdminLoginError(e: unknown): never {
  if (isAdminDomainError(e, "AdminAuthError", ["invalid", "disabled"])) {
    throw new ApiError("ADMIN_INVALID_CREDENTIALS");
  }
  throw e;
}

/** 계정 관리 오류를 API 오류로 바꾼다. */
export function mapAdminAccountError(e: unknown): never {
  if (isAdminDomainError(e, "AdminAccountError", ["exists", "not_found", "forbidden", "weak_password", "last_super", "root_protected", "permission_exceeds"])) {
    switch (e.reason) {
      case "exists":
        throw new ApiError("ADMIN_ACCOUNT_EXISTS");
      case "weak_password":
        throw new ApiError("ADMIN_WEAK_PASSWORD");
      case "last_super":
        throw new ApiError("ADMIN_LAST_SUPER");
      case "root_protected":
        throw new ApiError("ADMIN_ROOT_PROTECTED");
      case "permission_exceeds":
        throw new ApiError("ADMIN_PERMISSION_EXCEEDS");
      case "not_found":
        throw new ApiError("NOT_FOUND");
      default:
        throw new ApiError("FORBIDDEN");
    }
  }
  throw e;
}
