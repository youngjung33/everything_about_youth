import { SignJWT, jwtVerify } from "jose";
import type { AdminRole } from "../domain/role";

/** 관리자 세션 쿠키 이름 */
export const ADMIN_SESSION_COOKIE = "eay_admin_session";
const ADMIN_JWT_USE = "admin";

/** Cookie 헤더에서 이름이 정확히 일치하는 관리자 세션 값. 접두·접미가 같은 쿠키는 무시한다. */
export function readAdminSessionCookie(header: string | null | undefined): string | null {
  if (!header) return null;
  for (const part of header.split(";")) {
    const trimmed = part.trim();
    const eq = trimmed.indexOf("=");
    if (eq <= 0) continue;
    if (trimmed.slice(0, eq) !== ADMIN_SESSION_COOKIE) continue;
    const value = trimmed.slice(eq + 1).trim();
    return value.length > 0 ? value : null;
  }
  return null;
}

/** 관리자 세션 쿠키에 담는 값 */
export interface AdminCookiePayload {
  sid: string; // 세션 id
  loginId: string; // 관리자 계정 id
  role: AdminRole; // 등급
}

/** 관리자 세션 JWT (쿠키 값). */
export async function signAdminSessionCookie(
  payload: AdminCookiePayload,
  secret: Uint8Array,
  issuer: string,
  audience: string,
  expiresAtIso: string,
): Promise<string> {
  const exp = Math.floor(new Date(expiresAtIso).getTime() / 1000);
  return new SignJWT({ loginId: payload.loginId, role: payload.role, use: ADMIN_JWT_USE })
    .setProtectedHeader({ alg: "HS256" })
    .setSubject(payload.sid)
    .setIssuer(issuer)
    .setAudience(audience)
    .setExpirationTime(exp)
    .sign(secret);
}

/** 쿠키 JWT 파싱. 실패 시 null */
export async function parseAdminSessionCookie(
  token: string | null | undefined,
  secret: Uint8Array,
  issuer: string,
  audience: string,
): Promise<AdminCookiePayload | null> {
  if (!token) return null;
  try {
    const { payload } = await jwtVerify(token, secret, { issuer, audience });
    if (payload.use !== ADMIN_JWT_USE || typeof payload.sub !== "string") return null;
    if (typeof payload.loginId !== "string" || typeof payload.role !== "string") return null;
    return { sid: payload.sub, loginId: payload.loginId, role: payload.role as AdminRole };
  } catch {
    return null;
  }
}

/** 관리자 세션 쿠키 옵션. HttpOnly·SameSite=Lax. */
export function adminCookieOptions(expiresAtIso: string, secure: boolean): {
  httpOnly: true;
  sameSite: "lax";
  path: string;
  expires: Date;
  secure: boolean;
} {
  return {
    httpOnly: true,
    sameSite: "lax",
    path: "/",
    expires: new Date(expiresAtIso),
    secure,
  };
}