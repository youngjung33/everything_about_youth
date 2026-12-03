import { z } from "zod";
import { emptyToUndefined } from "@/common/infrastructure/config/env";
import { type SourceId } from "../domain/enums";
import { parseSourceList } from "../domain/sync-sources";

/** 자동 수집 간격의 최솟값(분). 공공 API 와 기관 사이트에 부담을 주지 않기 위한 하한이다. */
export const MIN_SYNC_INTERVAL_MINUTES = 30;

const schema = z.object({
  JOBS_SYNC_SOURCES: z.preprocess(emptyToUndefined, z.string().optional()),
  JOBS_SYNC_INTERVAL_MINUTES: z.preprocess(emptyToUndefined, z.coerce.number().int().min(0).default(0)),
  JOBS_WORK24_API_KEY: z.preprocess(emptyToUndefined, z.string().optional()),
});

/** JobsConfig */
export interface JobsConfig {
  enabledSources: SourceId[]; // enabledSources
  syncIntervalMinutes: number; // syncIntervalMinutes
  work24ApiKey?: string; // 고용24 채용 API 키. 없으면 work24 소스는 건너뜀
}

/** loadJobsConfig 함수 */
export function loadJobsConfig(env: Record<string, string | undefined> = process.env): JobsConfig {
  const parsed = schema.parse(env);
  const interval = parsed.JOBS_SYNC_INTERVAL_MINUTES;
  if (interval > 0 && interval < MIN_SYNC_INTERVAL_MINUTES) {
    throw new Error(`JOBS_SYNC_INTERVAL_MINUTES 는 0(끔) 또는 ${MIN_SYNC_INTERVAL_MINUTES} 이상이어야 합니다.`);
  }
  return {
    enabledSources: parseSourceList(parsed.JOBS_SYNC_SOURCES),
    syncIntervalMinutes: interval,
    work24ApiKey: parsed.JOBS_WORK24_API_KEY,
  };
}
