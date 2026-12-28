import { z } from "zod";
import { emptyToUndefined } from "@/common/infrastructure/config/env";
import { type SourceId } from "../domain/enums";
import { parseSourceList } from "../domain/sync-sources";

/** 자동 수집 간격의 최솟값(분). 공공 API 와 기관 사이트에 부담을 주지 않기 위한 하한이다. */
export const MIN_SYNC_INTERVAL_MINUTES = 30;

/** 간격을 정하지 않았을 때의 자동 수집 간격(분) */
const DEFAULT_SYNC_INTERVAL_MINUTES = 60;

const schema = z.object({
  HOUSING_SYNC_SOURCES: z.preprocess(emptyToUndefined, z.string().optional()),
  /** 비어 있으면 기본 간격으로 수집하고, 0 이면 자동 수집을 하지 않는다. */
  HOUSING_SYNC_INTERVAL_MINUTES: z.preprocess(emptyToUndefined, z.coerce.number().int().min(0).default(DEFAULT_SYNC_INTERVAL_MINUTES)),
});

/** 임대주택 섹션 전용 설정 */
export interface HousingConfig {
  /** 비어 있으면 등록된 모든 소스 */
  enabledSources: SourceId[]; // 비어 있으면 등록된 모든 소스
  /** 자동 수집 간격(분). 0 이면 끈다. */
  syncIntervalMinutes: number; // 자동 수집 간격(분). 0 이면 끈다
}

/** 환경 변수에서 임대주택 설정을 읽는다. */
export function loadHousingConfig(env: Record<string, string | undefined> = process.env): HousingConfig {
  const parsed = schema.parse(env);
  const interval = parsed.HOUSING_SYNC_INTERVAL_MINUTES;
  if (interval > 0 && interval < MIN_SYNC_INTERVAL_MINUTES) {
    throw new Error(`HOUSING_SYNC_INTERVAL_MINUTES 는 0(끔) 또는 ${MIN_SYNC_INTERVAL_MINUTES} 이상이어야 합니다.`);
  }
  return { enabledSources: parseSourceList(parsed.HOUSING_SYNC_SOURCES), syncIntervalMinutes: interval };
}
