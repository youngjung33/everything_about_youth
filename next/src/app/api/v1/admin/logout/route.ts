import { getAdminContainer } from "@/features/admin/admin-container";
import { adminJwtConfig } from "@/features/admin/admin-container";
import { ADMIN_SESSION_COOKIE, parseAdminSessionCookie } from "@/features/admin/presentation/admin-session-cookie";
import { apiHandler, respond } from "@/common/presentation/api/respond";

/** 요청마다 최신 관리자 데이터를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";
/** SQLite 등 네이티브 모듈을 쓰므로 Node.js 런타임. */
export const runtime = "nodejs";

/** POST — 관리자 로그아웃. 세션 쿠키를 지운다. */
export const POST = apiHandler(async (request) => {
  const token = request.headers.get("cookie")?.match(new RegExp(`${ADMIN_SESSION_COOKIE}=([^;]+)`))?.[1];
  const jwt = adminJwtConfig();
  const payload = await parseAdminSessionCookie(token, jwt.secret, jwt.issuer, jwt.audience);
  if (payload) await getAdminContainer().logout.execute(payload.sid);
  return respond({ status: 200, body: { ok: true } }, {
    "Set-Cookie": `${ADMIN_SESSION_COOKIE}=; HttpOnly; Path=/; Max-Age=0; SameSite=Lax`,
  });
});