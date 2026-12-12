import { ADMIN_ROLE_LABELS } from "@/features/admin/domain/role";
import { hasAnyAdminAccess } from "@/features/admin/domain/permissions";
import { requireAdminApi } from "@/features/admin/presentation/admin-auth";
import { apiHandler, respond } from "@/common/presentation/api/respond";
import { ApiError } from "@/common/presentation/api/errors";

/** 요청마다 최신 관리자 데이터를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";
/** SQLite 등 네이티브 모듈을 쓰므로 Node.js 런타임. */
export const runtime = "nodejs";

/** GET — 현재 관리자 세션. */
export const GET = apiHandler(async (request) => {
  const session = await requireAdminApi(request, "sync_view");
  if (!hasAnyAdminAccess(session.permissions)) throw new ApiError("FORBIDDEN");
  return respond({
    status: 200,
    body: {
      loginId: session.loginId,
      role: session.role,
      roleLabel: ADMIN_ROLE_LABELS[session.role],
      isRoot: session.isRoot,
      permissions: session.permissions,
    },
  });
});