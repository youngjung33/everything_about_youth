import { ApiError } from "@/common/presentation/api/errors";
import { financeSyncQuerySchema } from "@/common/presentation/api/schemas/finance-schemas";
import { parseSearchParams } from "@/common/presentation/api/validate";
import { parseSourceList } from "@/features/finance/domain/sync-sources";
import type { SourceId } from "@/features/finance/domain/enums";

/** 관리자 동기화 API 의 source 쿼리를 SourceId[] 로 파싱한다. */
export function sourcesFromSyncQuery(params: URLSearchParams): SourceId[] {
  const { source } = parseSearchParams(params, financeSyncQuerySchema);
  try {
    return parseSourceList(source);
  } catch {
    throw new ApiError("BAD_REQUEST", { details: { fields: [{ field: "source", issue: "invalid_enum" }] } });
  }
}
