import type { SourceId } from "@/features/housing/domain/enums";
import { createNotice, isSameNotice, mergeNotice } from "@/features/housing/domain/identity";
import { getNoticeStatus, type Notice } from "@/features/housing/domain/notice";
import { hasSameSourceDates } from "@/features/housing/domain/source-dates";
import type { NoticeRepository } from "../ports/notice-repository";
import { SourceSkippedError, type NoticeSourcePort } from "../ports/notice-source";
import type { OfficialPeriodCheck, OfficialPeriodPort } from "../ports/official-period";
import type { SyncRunRepository, SyncRunStatus } from "../ports/sync-run-repository";
import type { Clock, Logger } from "@/common/application/system";
import { orderDateRange, shiftDays, todayInKst } from "@/common/domain/date";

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

function isClosed(notice: Notice, today: string): boolean {
  return getNoticeStatus(notice, today) === "closed";
}

/** 새로 병합한 공고에 저장돼 있던 날짜와 공식 마감 여부를 되돌린다. */
function keepDates(notice: Notice, before: Notice): Notice {
  const { applicationStart, applicationEnd, winnerAnnouncementDate, receptionClosed } = before;
  return { ...notice, applicationStart, applicationEnd, winnerAnnouncementDate, receptionClosed };
}

/** LH 상세 주소가 있는 공고인지 본다. */
function isLhNotice(notice: Notice): boolean {
  return [notice.url, ...notice.sources.map((source) => source.url)].some((url) => Boolean(url?.includes("apply.lh.or.kr")));
}

/** 최근에 닫혔거나 아직 마감일이 남은 LH 공고는 저장 전에 공식 원문을 다시 본다. */
function needsRecentOfficialRecheck(notice: Notice, today: string): boolean {
  if (!isLhNotice(notice)) return false;
  const end = orderDateRange(notice.applicationStart, notice.applicationEnd).end;
  return !end || end >= shiftDays(today, -7);
}

/** 이미 끝난 공고가 아니고, 새 공고이거나 저장된 날짜와 달라지면 true. */
function needsOfficialCheck(before: Notice | undefined, after: Notice, today: string): boolean {
  if (needsRecentOfficialRecheck(after, today) || (before && needsRecentOfficialRecheck(before, today))) return true;
  const closed = isClosed(after, today);
  if (!before) return !closed;
  if (closed && isClosed(before, today)) return false;
  return (
    before.applicationStart !== after.applicationStart ||
    before.applicationEnd !== after.applicationEnd ||
    before.winnerAnnouncementDate !== after.winnerAnnouncementDate
  );
}

/** 외부 소스에서 공고를 가져와 저장소에 반영한다. */
export class SyncNoticesFromSource {
  private current: { ids: Set<SourceId>; done: Promise<SourceSyncResult[]> } | null = null; // 진행 중인 수집

  constructor(
    private readonly sources: NoticeSourcePort[],
    private readonly repo: NoticeRepository,
    private readonly runs: SyncRunRepository,
    private readonly clock: Clock,
    private readonly logger: Logger,
    private readonly refreshLhStatus?: (today: string) => Promise<void>,
    private readonly officialPeriod?: OfficialPeriodPort,
  ) {}

  /**
   * sourceIds 를 생략하면 등록된 모든 소스를 순차 실행한다. 한 소스의 실패는 다른 소스에 영향을 주지 않는다.
   * 이미 수집 중인 소스만 요청하면 그 결과를 함께 쓰고, 아니면 앞선 수집이 끝난 뒤 실행한다.
   */
  async execute(sourceIds?: SourceId[]): Promise<SourceSyncResult[]> {
    const targets = this.sources.filter((s) => !sourceIds || sourceIds.length === 0 || sourceIds.includes(s.id));
    const ids = new Set(targets.map((s) => s.id));
    while (this.current) {
      const { ids: running, done } = this.current;
      if ([...ids].every((id) => running.has(id))) return (await done).filter((result) => ids.has(result.source));
      await done.catch(() => undefined);
    }
    const run = { ids, done: this.runAll(targets) };
    this.current = run;
    try {
      return await run.done;
    } finally {
      if (this.current === run) this.current = null;
    }
  }

  private async runAll(targets: NoticeSourcePort[]): Promise<SourceSyncResult[]> {
    const results: SourceSyncResult[] = [];
    await this.repairStored();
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

  /** 수집 범위 밖의 공고까지 분류·지역을 고친다. 실패해도 수집은 계속한다. */
  async repairStored(): Promise<number> {
    try {
      const repaired = (await this.repo.repairClassification?.()) ?? 0;
      if (repaired > 0) this.logger.info(`[housing] 저장된 공고 ${repaired}건의 공급유형·지역을 보정했습니다.`);
      return repaired;
    } catch (e) {
      this.logger.warn(`[housing] 저장된 공고 보정 실패: ${e instanceof Error ? e.message : String(e)}`);
      return 0;
    }
  }

  /** 새 공고나 날짜가 바뀌는 공고는 저장 전에 공식 원문을 확인해, 틀린 접수 상태가 잠깐이라도 보이지 않게 한다. */
  private async confirmPeriods(notices: Notice[], existing: Notice[]): Promise<Notice[]> {
    if (!this.officialPeriod) return notices;
    const today = todayInKst(this.clock.now());
    const saved = new Map(existing.map((notice) => [notice.id, notice]));
    const knownSources = existing.flatMap((notice) => notice.sources);
    const result: Notice[] = [];
    for (const notice of notices) {
      const before = saved.get(notice.id);
      const unchanged = before !== undefined && hasSameSourceDates(knownSources, notice.sources); // API 가 새 날짜를 주지 않음
      if (
        before &&
        unchanged &&
        isClosed(before, today) &&
        isClosed(notice, today) &&
        !needsRecentOfficialRecheck(before, today) &&
        !needsRecentOfficialRecheck(notice, today)
      ) {
        result.push(keepDates(notice, before));
        continue;
      }
      if (!needsOfficialCheck(before, notice, today)) {
        result.push(before ? { ...notice, receptionClosed: before.receptionClosed ?? notice.receptionClosed } : notice);
        continue;
      }
      const checked = await this.checkOfficial(notice, today);
      if (checked.status === "confirmed") {
        const { start, end } = orderDateRange(checked.start, checked.end);
        const winner = checked.winner === undefined ? notice.winnerAnnouncementDate : checked.winner;
        const receptionClosed = checked.closed === undefined ? Boolean(notice.receptionClosed) : checked.closed;
        result.push({ ...notice, applicationStart: start, applicationEnd: end, winnerAnnouncementDate: winner, receptionClosed });
      } else if (checked.status === "failed" && before && unchanged) {
        // 원문은 못 읽었고 API 도 새 날짜를 주지 않았다. 지난번에 확인한 날짜를 지킨다.
        result.push(keepDates(notice, before));
      } else {
        result.push(notice);
      }
    }
    return result;
  }

  private async checkOfficial(notice: Notice, today: string): Promise<OfficialPeriodCheck> {
    try {
      return await this.officialPeriod!.check(notice, today);
    } catch (e) {
      this.logger.warn(`공식 접수기간 확인 실패 (${notice.id}): ${e instanceof Error ? e.message : String(e)}`);
      return { status: "failed" };
    }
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
      const listed = source.listedExternalIds?.() ?? null;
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
      const saved = await this.confirmPeriods(dedupeBatch(merged), existing);
      const { inserted, updated } = await this.repo.upsertMany(saved);
      const stale = [...absorbed].filter((id) => !saved.some((notice) => notice.id === id));
      if (stale.length > 0) await this.repo.deleteByIds?.(stale);
      if ((source.id === "sh" || source.id === "ih" || source.id === "gh") && drafts.length > 0) {
        const keep = drafts.flatMap((draft) => draft.sources.filter((s) => s.source === source.id).map((s) => s.externalId));
        await this.repo.closeUndatedMissing?.(source.id, keep, todayInKst(this.clock.now()));
      }
      if (source.id === "myhome" && listed && listed.length > 0) {
        const closed = (await this.repo.closeUndatedExclusive?.("myhome", listed, todayInKst(this.clock.now()))) ?? 0;
        if (closed > 0) this.logger.info(`[myhome] 목록에서 사라진 무날짜 공고 ${closed}건을 마감했습니다.`);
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

