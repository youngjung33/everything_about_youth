import { adminJwtConfig, getAdminContainer } from "@/features/admin/admin-container";
import { getCommonContainer } from "@/common/common-container";
import { adminCookieOptions, ADMIN_SESSION_COOKIE, signAdminSessionCookie } from "@/features/admin/presentation/admin-session-cookie";
import { mapAdminLoginError } from "@/features/admin/presentation/admin-auth";
import { apiHandler, respond } from "@/common/presentation/api/respond";
import { parseJsonBody } from "@/common/presentation/api/validate";
import { z } from "zod";

/** 요청마다 최신 관리자 데이터를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";
/** SQLite 등 네이티브 모듈을 쓰므로 Node.js 런타임. */
export const runtime = "nodejs";

const bodySchema = z.object({
  loginId: z.string().min(1),
  password: z.string().min(1),
});

/** 관리자 로그인. HttpOnly 쿠키에 세션 JWT 를 심는다. */
export const POST = apiHandler(async (request) => {
  const container = getAdminContainer();
  await container.ensureBootstrap();
  const json = await parseJsonBody(request, bodySchema);
  const common = getCommonContainer();
  const nowMs = common.clock.now().getTime();
  try {
    const result = await container.login.execute(json.loginId, json.password, common.clock.now().toISOString(), nowMs);
    const jwt = adminJwtConfig();
    const cookieValue = await signAdminSessionCookie(
      { sid: result.sessionId, loginId: result.loginId, role: result.role },
      jwt.secret,
      jwt.issuer,
      jwt.audience,
      result.expiresAt,
    );
    const secure = process.env.NODE_ENV === "production";
    const opts = adminCookieOptions(result.expiresAt, secure);
    return respond(
      { status: 200, body: { loginId: result.loginId, role: result.role } },
      {
        "Set-Cookie": `${ADMIN_SESSION_COOKIE}=${cookieValue}; HttpOnly; Path=/; SameSite=Lax${secure ? "; Secure" : ""}; Expires=${opts.expires.toUTCString()}`,
      },
    );
  } catch (e) {
    return mapAdminLoginError(e);
  }
});