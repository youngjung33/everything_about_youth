import { UnknownFeatureError } from "@/common/application/feature-flags";
import { ApiError } from "@/common/presentation/api/errors";
import { apiHandler, respond } from "@/common/presentation/api/respond";
import { canOpenFeatureFlags } from "@/features/admin/domain/permissions";
import { applyFeatureFlagCommand, parseFeatureFlagCommand } from "@/features/admin/presentation/admin-feature-flags";
import { getVerifiedAdminSession } from "@/features/admin/presentation/admin-auth";
import { getFeatureFlags } from "@/features/registry";

/** 요청마다 최신 관리자 데이터를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";
/** SQLite 등 네이티브 모듈을 쓰므로 Node.js 런타임. */
export const runtime = "nodejs";

/** POST — 서비스 켜기·끄기. */
export const POST = apiHandler(async (request) => {
  const session = await getVerifiedAdminSession();
  if (!session) throw new ApiError("ADMIN_AUTH_REQUIRED");
  if (!canOpenFeatureFlags(session)) throw new ApiError("FORBIDDEN");

  let command;
  try {
    command = parseFeatureFlagCommand(await request.json());
  } catch (e) {
    throw new ApiError("BAD_REQUEST", { message: e instanceof Error ? e.message : "요청이 올바르지 않습니다." });
  }

  const flags = getFeatureFlags();
  try {
    await applyFeatureFlagCommand(flags, command);
  } catch (e) {
    if (e instanceof UnknownFeatureError) throw new ApiError("NOT_FOUND", { message: "알 수 없는 서비스입니다." });
    throw e;
  }

  const feature = (await flags.list()).find((state) => state.id === command.id) ?? null;
  return respond({ status: 200, body: { ok: true, feature } });
});
