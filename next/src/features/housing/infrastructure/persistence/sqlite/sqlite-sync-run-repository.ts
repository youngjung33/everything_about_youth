import { and, count, desc, eq, gt, isNotNull, max, sql } from "drizzle-orm";
import type { SourceFreshness, SyncRun, SyncRunFinish, SyncRunRepository, SyncRunStatus } from "@/features/housing/application/ports/sync-run-repository";
import type { SourceId } from "@/features/housing/domain/enums";
import type { SqliteDb } from "@/common/infrastructure/persistence/sqlite/client";
import { syncRuns } from "./schema";

/** DB 행 → 도메인 SyncRun */
function toRun(r: typeof syncRuns.$inferSelect): SyncRun {
  return {
    id: r.id,
    source: r.source as SourceId,
    status: r.status as SyncRunStatus,
    startedAt: r.startedAt,
    finishedAt: r.finishedAt,
    fetchedCount: r.fetchedCount,
    insertedCount: r.insertedCount,
    updatedCount: r.updatedCount,
    error: r.error,
  };
}

/** 수집 실행 이력 SQLite 저장소 */
export class SqliteSyncRunRepository implements SyncRunRepository {
  constructor(private readonly db: SqliteDb) {}

  async start(source: SourceId, startedAt: string): Promise<number> {
    const row = this.db.insert(syncRuns).values({ source, status: "running", startedAt }).returning({ id: syncRuns.id }).get();
    return row.id;
  }

  async finish(id: number, r: SyncRunFinish): Promise<void> {
    this.db
      .update(syncRuns)
      .set({
        status: r.status,
        finishedAt: r.finishedAt,
        fetchedCount: r.fetchedCount,
        insertedCount: r.insertedCount,
        updatedCount: r.updatedCount,
        error: r.error ?? null,
      })
      .where(eq(syncRuns.id, id))
      .run();
  }

  async listRecent(limit: number): Promise<SyncRun[]> {
    return this.db.select().from(syncRuns).orderBy(desc(syncRuns.id)).limit(limit).all().map(toRun);
  }

  async lastSuccessAt(): Promise<string | null> {
    const row = this.db
      .select({ finishedAt: syncRuns.finishedAt })
      .from(syncRuns)
      .where(and(eq(syncRuns.status, "success"), isNotNull(syncRuns.finishedAt)))
      .orderBy(desc(syncRuns.finishedAt))
      .limit(1)
      .get();
    return row?.finishedAt ?? null;
  }

  async freshnessPerSource(): Promise<SourceFreshness[]> {
    const groups = this.db
      .select({
        source: syncRuns.source,
        lastId: max(syncRuns.id),
        successId: sql<number | null>`max(case when ${syncRuns.status} = 'success' then ${syncRuns.id} end)`,
      })
      .from(syncRuns)
      .groupBy(syncRuns.source)
      .all();
    const byId = (id: number) => this.db.select().from(syncRuns).where(eq(syncRuns.id, id)).get();
    return groups.flatMap(({ source, lastId, successId }) => {
      const last = lastId === null ? undefined : byId(lastId);
      if (!last) return [];
      const failures = this.db
        .select({ n: count() })
        .from(syncRuns)
        .where(and(eq(syncRuns.source, source), gt(syncRuns.id, successId ?? 0)))
        .get();
      return [
        {
          source: source as SourceId,
          lastSuccessAt: successId === null ? null : (byId(successId)?.finishedAt ?? null),
          lastAttemptAt: last.finishedAt ?? last.startedAt,
          failures: failures?.n ?? 0,
        },
      ];
    });
  }

  async latestPerSource(): Promise<SyncRun[]> {
    const rows = this.db.select().from(syncRuns).orderBy(desc(syncRuns.id)).all();
    const seen = new Set<string>();
    const latest: SyncRun[] = [];
    for (const r of rows) {
      if (seen.has(r.source)) continue;
      seen.add(r.source);
      latest.push(toRun(r));
    }
    return latest;
  }
}
