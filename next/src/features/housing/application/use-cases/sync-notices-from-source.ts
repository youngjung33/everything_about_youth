import type { SourceId } from "@/features/housing/domain/enums";
import { createNotice, isSameNotice, mergeNotice } from "@/features/housing/domain/identity";
import type { Notice } from "@/features/housing/domain/notice";
import type { NoticeRepository } from "../ports/notice-repository";
import { SourceSkippedError, type NoticeSourcePort } from "../ports/notice-source";
import type { SyncRunRepository, SyncRunStatus } from "../ports/sync-run-repository";
import type { Clock, Logger } from "@/common/application/system";
import { todayInKst } from "@/common/domain/date";

/** 소스별 수집 실행 결과 요약 */
export interface SourceSyncResult {
  source: SourceId; // 데이터 소스
  status: Exclude<SyncRunStatus, "running">; // 한 소스 수집 결과
  fetched: number; // 가져온 건수
  inserted: number; // 신규 삽입 건수
  updated: number; // 기존 갱신 건수
  error?: string; // 오류 메시지
}

/** 같은 배치 안의 중복 공고를 병합한다. */
export function dedupeBatch(notices: Notice[]): Notice[] {
  const result: Notice[] = [];
  for (const notice of notices) {
    const idx = result.findIndex((r) => isSameNotice(r, notice));
    if (idx >= 0) result[idx] = mergeNotice(result[idx]!, notice);
    else result.push(notice);
  }
  return result;
}

/** 외부 소스에서 공고를 가져와 저장소에 반영한다. */
export class SyncNoticesFromSource {
  constructor(
    private readonly sources: NoticeSourcePort[],
    private readonly repo: NoticeRepository,
    private readonly runs: SyncRunRepository,
    private readonly clock: Clock,
    private readonly logger: Logger,
    private readonly refreshLhStatus?: (today: string) => Promise<void>,
  ) {}

  /** sourceIds 를 생략하면 등록된 모든 소스를 순차 실행한다. 한 소스의 실패는 다른 소스에 영향을 주지 않는다. */
  async execute(sourceIds?: SourceId[]): Promise<SourceSyncResult[]> {
    const targets = this.sources.filter((s) => !sourceIds || sourceIds.length === 0 || sourceIds.includes(s.id));
    const results: SourceSyncResult[] = [];
    for (const source of targets) {
      results.push(await this.syncOne(source));
    }
    if (
      this.refreshLhStatus &&
      results.some((result) => (result.source === "lh" || result.source === "myhome") && result.status === "success")
    ) {
      await this.refreshLhStatus(todayInKst(this.clock.now()));
    }
    return results;
  }

  private async syncOne(source: NoticeSourcePort): Promise<SourceSyncResult> {
    const startedAt = this.clock.now().toISOString();
    const runId = await this.runs.start(source.id, startedAt);

    const availability = source.checkAvailability();
    if (!availability.available) {
      const error = availability.reason ?? "사용할 수 없는 소스";
      this.logger.warn(`[${source.id}] 건너뜀: ${error}`);
      await this.runs.finish(runId, {
        status: "skipped",
        finishedAt: this.clock.now().toISOString(),
        fetchedCount: 0,
        insertedCount: 0,
        updatedCount: 0,
        error,
      });
      return { source: source.id, status: "skipped", fetched: 0, inserted: 0, updated: 0, error };
    }

    try {
      const drafts = await source.fetchNotices({ fetchedAt: startedAt });
      const incoming = dedupeBatch(drafts.map(createNotice));
      const existing = await this.repo.findExistingFor(incoming);
      const absorbed = new Set<string>();
      const merged = incoming.map((notice) => {
        const matches = existing.filter((e) => isSameNotice(e, notice));
        if (matches.length === 0) return notice;
        const base = matches.find((m) => m.applicationStart) ?? matches[0]!;
        let acc = base;
        for (const match of matches) {
          if (match.id !== acc.id) acc = mergeNotice(acc, match);
        }
        acc = mergeNotice(acc, notice);
        for (const match of matches) {
          if (match.id !== acc.id) absorbed.add(match.id);
        }
        return acc;
      });
      const saved = dedupeBatch(merged);
      const { inserted, updated } = await this.repo.upsertMany(saved);
      const stale = [...absorbed].filter((id) => !saved.some((notice) => notice.id === id));
      if (stale.length > 0) await this.repo.deleteByIds?.(stale);
      if ((source.id === "sh" || source.id === "ih" || source.id === "gh") && drafts.length > 0) {
        const keep = drafts.flatMap((draft) => draft.sources.filter((s) => s.source === source.id).map((s) => s.externalId));
        await this.repo.closeUndatedMissing?.(source.id, keep, todayInKst(this.clock.now()));
      }
      if (source.id === "lh" && drafts.length > 0) {
        const keep = drafts.flatMap((draft) => draft.sources.filter((s) => s.source === "lh").map((s) => s.externalId));
        await this.repo.closeSupersededMissing?.("lh", keep, todayInKst(this.clock.now()));
        await this.repo.backfillLhRegions?.();
      }

      await this.runs.finish(runId, {
        status: "success",
        finishedAt: this.clock.now().toISOString(),
        fetchedCount: drafts.length,
        insertedCount: inserted,
        updatedCount: updated,
      });
      this.logger.info(`[${source.id}] 완료: 수집 ${drafts.length}, 신규 ${inserted}, 갱신 ${updated}`);
      return { source: source.id, status: "success", fetched: drafts.length, inserted, updated };
    } catch (e) {
      const error = e instanceof Error ? e.message : String(e);
      if (e instanceof SourceSkippedError) {
        this.logger.warn(`[${source.id}] 건너뜀: ${error}`);
        await this.runs.finish(runId, {
          status: "skipped",
          finishedAt: this.clock.now().toISOString(),
          fetchedCount: 0,
          insertedCount: 0,
          updatedCount: 0,
          error,
        });
        return { source: source.id, status: "skipped", fetched: 0, inserted: 0, updated: 0, error };
      }
      this.logger.error(`[${source.id}] 실패: ${error}`);
      await this.runs.finish(runId, {
        status: "failed",
        finishedAt: this.clock.now().toISOString(),
        fetchedCount: 0,
        insertedCount: 0,
        updatedCount: 0,
        error,
      });
      return { source: source.id, status: "failed", fetched: 0, inserted: 0, updated: 0, error };
    }
  }
}

