import { ApiError } from "@/common/presentation/api/errors";
import { benefitsSyncQuerySchema } from "@/common/presentation/api/schemas/benefits-schemas";
import { parseSearchParams } from "@/common/presentation/api/validate";
import { parseSourceList } from "@/features/benefits/domain/sync-sources";
import type { SourceId } from "@/features/benefits/domain/enums";

/** 관리자 동기화 API 의 source 쿼리를 SourceId[] 로 파싱한다. */
export function sourcesFromSyncQuery(params: URLSearchParams): SourceId[] {
  const { source } = parseSearchParams(params, benefitsSyncQuerySchema);
  try {
    return parseSourceList(source);
  } catch {
    throw new ApiError("BAD_REQUEST", { details: { fields: [{ field: "source", issue: "invalid_enum" }] } });
  }
}
