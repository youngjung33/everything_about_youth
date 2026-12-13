import { ApiError } from "@/common/presentation/api/errors";
import { livingSyncQuerySchema } from "@/common/presentation/api/schemas/living-schemas";
import { parseSearchParams } from "@/common/presentation/api/validate";
import { parseSourceList } from "@/features/living/domain/sync-sources";
import type { SourceId } from "@/features/living/domain/enums";

/** 관리자 동기화 API 의 source 쿼리를 SourceId[] 로 파싱한다. */
export function sourcesFromSyncQuery(params: URLSearchParams): SourceId[] {
  const { source } = parseSearchParams(params, livingSyncQuerySchema);
  try {
    return parseSourceList(source);
  } catch {
    throw new ApiError("BAD_REQUEST", { details: { fields: [{ field: "source", issue: "invalid_enum" }] } });
  }
}
