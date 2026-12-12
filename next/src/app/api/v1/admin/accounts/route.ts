import { parseAdminRole } from "@/features/admin/domain/role";
import { getAdminContainer } from "@/features/admin/admin-container";
import { getCommonContainer } from "@/common/infrastructure/container";
import { mapAdminAccountError, requireAdminApi } from "@/features/admin/presentation/admin-auth";
import { toAdminAccountApiItem } from "@/features/admin/presentation/admin-account-api";
import { adminDevDiagnosticsEnabled } from "@/features/admin/presentation/admin-dev-diagnostics";
import { parseAdminAccountListSort } from "@/features/admin/presentation/admin-account-list-sort";
import { apiHandler, respond } from "@/common/presentation/api/respond";
import { parseJsonBody } from "@/common/presentation/api/validate";
import { z } from "zod";
import { ApiError } from "@/common/presentation/api/errors";
import { adminPermissionsOverrideSchema } from "@/features/admin/presentation/admin-permissions-override-zod";
import type { AdminPermissionsOverride } from "@/features/admin/domain/permissions";

/** 요청마다 최신 관리자 데이터를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";
/** SQLite 등 네이티브 모듈을 쓰므로 Node.js 런타임. */
export const runtime = "nodejs";

/** GET — 관리자 계정 목록. */
export const GET = apiHandler(async (request) => {
  const session = await requireAdminApi(request, "account_list");
  const url = new URL(request.url);
  const verbose = url.searchParams.get("verbose") === "1" && adminDevDiagnosticsEnabled(session);
  const listSort = parseAdminAccountListSort(url.searchParams.get("sort"), url.searchParams.get("order"));
  const rows = await getAdminContainer().listAccounts.execute(listSort);
  return respond({
    status: 200,
    body: {
      items: rows.map((a) => toAdminAccountApiItem(session, a, { verbose })),
      meta: {
        readOnly: session.permissions.accounts.page !== "edit",
        verbose,
        sort: listSort.field,
        order: listSort.order,
      },
    },
  });
});

const createSchema = z.object({
  loginId: z.string().min(2),
  password: z.string().min(6),
  role: z.string(),
  permissionsOverride: adminPermissionsOverrideSchema,
});

/** POST — 관리자 계정 생성. */
export const POST = apiHandler(async (request) => {
  const session = await requireAdminApi(request, "account_create");
  const body = await parseJsonBody(request, createSchema);
  const role = parseAdminRole(body.role);
  if (!role) throw new ApiError("BAD_REQUEST");
  try {
    await getAdminContainer().createAccount.execute(
      { loginId: session.loginId, role: session.role, permissions: session.permissions },
      {
        loginId: body.loginId,
        password: body.password,
        role,
        createdBy: session.loginId,
        permissionsOverride: (body.permissionsOverride ?? null) as AdminPermissionsOverride | null,
      },
      getCommonContainer().clock.now().toISOString(),
    );
    return respond({ status: 201, body: { ok: true } });
  } catch (e) {
    mapAdminAccountError(e);
  }
});