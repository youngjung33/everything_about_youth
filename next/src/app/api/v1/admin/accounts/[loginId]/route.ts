import { getAdminContainer } from "@/features/admin/admin-container";
import { getCommonContainer } from "@/common/infrastructure/container";
import { mapAdminAccountError, requireAdminApi } from "@/features/admin/presentation/admin-auth";
import { parseAdminRole } from "@/features/admin/domain/role";
import type { AdminPermissionsOverride } from "@/features/admin/domain/permissions";
import { apiHandler, respond } from "@/common/presentation/api/respond";
import { parseJsonBody } from "@/common/presentation/api/validate";
import { z } from "zod";
import { ApiError } from "@/common/presentation/api/errors";
import { adminPermissionsOverrideSchema } from "@/features/admin/presentation/admin-permissions-override-zod";

/** 요청마다 최신 관리자 데이터를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";
/** SQLite 등 네이티브 모듈을 쓰므로 Node.js 런타임. */
export const runtime = "nodejs";

const patchSchema = z.object({
  role: z.string().optional(),
  disabled: z.boolean().optional(),
  newPassword: z.string().min(6).optional(),
  permissionsOverride: adminPermissionsOverrideSchema,
  clearPermissionsOverride: z.boolean().optional(),
});

/** PATCH — 관리자 계정 수정. */
export const PATCH = apiHandler(async (request, ctx: { params: Promise<{ loginId: string }> }) => {
  const session = await requireAdminApi(request, "account_update");
  const { loginId } = await ctx.params;
  const body = await parseJsonBody(request, patchSchema);
  const patch: {
    role?: import("@/features/admin/domain/role").AdminRole;
    disabled?: boolean;
    newPassword?: string;
    permissionsOverride?: AdminPermissionsOverride | null;
    clearPermissionsOverride?: boolean;
  } = {};
  if (body.role !== undefined) {
    const role = parseAdminRole(body.role);
    if (!role) throw new ApiError("BAD_REQUEST");
    patch.role = role;
  }
  if (body.disabled !== undefined) patch.disabled = body.disabled;
  if (body.newPassword !== undefined) patch.newPassword = body.newPassword;
  if (body.clearPermissionsOverride) patch.clearPermissionsOverride = true;
  if (body.permissionsOverride !== undefined) {
    patch.permissionsOverride = body.permissionsOverride as AdminPermissionsOverride | null;
  }
  try {
    await getAdminContainer().updateAccount.execute(
      { loginId: session.loginId, role: session.role, permissions: session.permissions },
      loginId,
      patch,
      getCommonContainer().clock.now().toISOString(),
    );
    return respond({ status: 200, body: { ok: true } });
  } catch (e) {
    mapAdminAccountError(e);
  }
});