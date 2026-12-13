import { getAdminContainer } from "@/features/admin/admin-container";
import { getCommonContainer } from "@/common/common-container";
import { mapAdminAccountError, mapAdminLoginError, requireAdminApi } from "@/features/admin/presentation/admin-auth";
import { apiHandler, respond } from "@/common/presentation/api/respond";
import { parseJsonBody } from "@/common/presentation/api/validate";
import { z } from "zod";

/** 요청마다 최신 관리자 데이터를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";
/** SQLite 등 네이티브 모듈을 쓰므로 Node.js 런타임. */
export const runtime = "nodejs";

const schema = z.object({
  currentPassword: z.string().min(1),
  newPassword: z.string().min(1),
});

/** POST — 본인 비밀번호 변경. */
export const POST = apiHandler(async (request) => {
  const session = await requireAdminApi(request, "password_change_self");
  const body = await parseJsonBody(request, schema);
  try {
    await getAdminContainer().changePassword.execute(
      session.loginId,
      body.currentPassword,
      body.newPassword,
      getCommonContainer().clock.now().toISOString(),
    );
    return respond({ status: 200, body: { ok: true } });
  } catch (e) {
    try {
      mapAdminLoginError(e);
    } catch {
      mapAdminAccountError(e);
    }
  }
});