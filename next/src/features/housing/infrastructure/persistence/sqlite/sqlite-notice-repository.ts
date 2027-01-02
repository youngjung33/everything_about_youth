import { and, asc, eq, exists, gte, inArray, isNull, lte, notExists, or, sql, type SQL } from "drizzle-orm";
import { orderDateRange, type IsoDate } from "@/common/domain/date";
import { resolveSidos, type Sido } from "@/common/domain/region";
import { classificationChanged, normalizeCatalogClassification } from "@/features/housing/domain/catalog-repair";
import { repairSwappedPeriod } from "@/features/housing/infrastructure/sources/crawlers/board-text";
import { isRecord, str } from "@/common/infrastructure/http/mapping";
import { catalogStatusConds, deadlineOrderBy } from "@/common/infrastructure/persistence/sqlite/catalog-dates";
import type {
  NoticeRepository,
  NoticeSearchQuery,
  NoticeSearchResult,
  UpsertResult,
} from "@/features/housing/application/ports/notice-repository";
import type { HousingType, SourceId, SupplyType } from "@/features/housing/domain/enums";
import { isSameNotice, normalizeOrganization, normalizeTitle } from "@/features/housing/domain/identity";
import { summarizeUnits, type Complex, type Notice, type NoticeSourceRef } from "@/features/housing/domain/notice";
import { agencyUrlFromRaw, isLhApplyUrl } from "@/features/housing/infrastructure/sources/official-links";
import type { SqliteDb } from "@/common/infrastructure/persistence/sqlite/client";
import { complexes, noticeHousingTypes, noticeRegions, noticeSources, notices, unitTypes } from "./schema";

/** SQLite 기반 공고 저장소. Postgres 이전 시 쿼리 조건 로직만 포팅한다. */
const CHUNK = 500; // IN 절·배치 조회 분할 크기

/** 닫힌 LH 공고를 다시 확인하는 기간(일). 마지막 날 접수 시간이 끝나 하루 앞당겨 닫은 공고의 공식 마감일을 되찾는다. */
const LH_RECHECK_DAYS = 7;

/** 배열을 고정 크기 청크로 나눈다. */
function chunk<T>(items: T[], size = CHUNK): T[][] {
  const out: T[][] = [];
  for (let i = 0; i < items.length; i += size) out.push(items.slice(i, i + size));
  return out;
}

/** LIKE 패턴에서 %, _ 이스케이프 */
function escapeLike(value: string): string {
  return value.replace(/[\\%_]/g, (c) => `\\${c}`);
}

/** 공고 검색·조회·upsert SQLite 구현 */
export class SqliteNoticeRepository implements NoticeRepository {
  constructor(private readonly db: SqliteDb) {}

  // ---------------------------------------------------------------- search

  private buildWhere(q: NoticeSearchQuery): SQL | undefined {
    const conds: SQL[] = [];

    const statuses = q.statuses && q.statuses.length > 0 ? q.statuses : (["open", "upcoming"] as const);
    conds.push(
      or(...catalogStatusConds(statuses, notices.applicationStart, notices.applicationEnd, q.today, notices.receptionClosed))!,
    );

    if (q.sidos && q.sidos.length > 0) {
      const regionConds: SQL[] = [inArray(noticeRegions.sido, q.sidos)];
      if (q.sigungu) {
        // 시군구 미상('')인 공고는 숨기지 않는다.
        regionConds.push(or(eq(noticeRegions.sigungu, q.sigungu), eq(noticeRegions.sigungu, ""))!);
      }
      // 지역 정보가 없는 공고(전국/미상)는 숨기지 않는다.
      conds.push(
        or(
          exists(
            this.db
              .select({ one: sql`1` })
              .from(noticeRegions)
              .where(and(eq(noticeRegions.noticeId, notices.id), ...regionConds)),
          ),
          notExists(this.db.select({ one: sql`1` }).from(noticeRegions).where(eq(noticeRegions.noticeId, notices.id))),
        )!,
      );
    }

    if (q.supplyTypes && q.supplyTypes.length > 0) conds.push(inArray(notices.supplyType, q.supplyTypes));

    if (q.housingTypes && q.housingTypes.length > 0) {
      // 주택유형을 알 수 없는 공고는 숨기지 않는다.
      conds.push(
        or(
          exists(
            this.db
              .select({ one: sql`1` })
              .from(noticeHousingTypes)
              .where(and(eq(noticeHousingTypes.noticeId, notices.id), inArray(noticeHousingTypes.housingType, q.housingTypes))),
          ),
          notExists(this.db.select({ one: sql`1` }).from(noticeHousingTypes).where(eq(noticeHousingTypes.noticeId, notices.id))),
        )!,
      );
    }

    if (q.maxDeposit !== undefined) conds.push(or(isNull(notices.minDeposit), lte(notices.minDeposit, q.maxDeposit))!);
    if (q.maxMonthlyRent !== undefined)
      conds.push(or(isNull(notices.minMonthlyRent), lte(notices.minMonthlyRent, q.maxMonthlyRent))!);
    if (q.minAreaM2 !== undefined) conds.push(or(isNull(notices.maxAreaM2), gte(notices.maxAreaM2, q.minAreaM2))!);
    if (q.maxAreaM2 !== undefined) conds.push(or(isNull(notices.minAreaM2), lte(notices.minAreaM2, q.maxAreaM2))!);

    const keyword = q.keyword?.trim();
    if (keyword) {
      const pattern = `%${escapeLike(keyword)}%`;
      conds.push(
        or(
          sql`${notices.title} LIKE ${pattern} ESCAPE '\\'`,
          sql`${notices.organization} LIKE ${pattern} ESCAPE '\\'`,
          exists(
            this.db
              .select({ one: sql`1` })
              .from(complexes)
              .where(
                and(
                  eq(complexes.noticeId, notices.id),
                  or(
                    sql`${complexes.name} LIKE ${pattern} ESCAPE '\\'`,
                    sql`${complexes.address} LIKE ${pattern} ESCAPE '\\'`,
                  ),
                ),
              ),
          ),
        )!,
      );
    }

    return and(...conds);
  }

  async search(q: NoticeSearchQuery): Promise<NoticeSearchResult> {
    const where = this.buildWhere(q);

    const totalRow = this.db.select({ count: sql<number>`count(*)` }).from(notices).where(where).get();
    const total = totalRow?.count ?? 0;

    const orderBy =
      q.sort === "latest"
        ? [sql`coalesce(${notices.announcementDate}, ${notices.applicationStart}, substr(${notices.createdAt}, 1, 10)) DESC`, asc(notices.id)]
        : deadlineOrderBy(notices.applicationStart, notices.applicationEnd, notices.id, q.today, notices.receptionClosed);

    let query = this.db.select({ id: notices.id }).from(notices).where(where).orderBy(...orderBy).$dynamic();
    if (q.limit !== undefined) query = query.limit(q.limit).offset(q.offset ?? 0);
    const ids = query.all().map((r) => r.id);

    const hydrated = this.hydrate(ids);
    return { items: hydrated, total };
  }

  async findById(id: string): Promise<Notice | null> {
    return this.hydrate([id])[0] ?? null;
  }

  async findByIds(ids: string[]): Promise<Notice[]> {
    return this.hydrate([...new Set(ids.filter(Boolean))]);
  }

  async findExistingFor(incoming: Notice[]): Promise<Notice[]> {
    const ids = new Set<string>();
    const mergeKeys = [...new Set(incoming.map((n) => n.mergeKey))];
    for (const keys of chunk(mergeKeys)) {
      for (const r of this.db.select({ id: notices.id }).from(notices).where(inArray(notices.mergeKey, keys)).all()) ids.add(r.id);
    }
    const bySource = new Map<string, Set<string>>();
    for (const n of incoming) {
      for (const s of n.sources) {
        const set = bySource.get(s.source) ?? new Set<string>();
        set.add(s.externalId);
        bySource.set(s.source, set);
      }
    }
    for (const [source, externalIds] of bySource) {
      for (const idsChunk of chunk([...externalIds])) {
        for (const row of this.db
          .select({ noticeId: noticeSources.noticeId })
          .from(noticeSources)
          .where(and(eq(noticeSources.source, source), inArray(noticeSources.externalId, idsChunk)))
          .all()) {
          ids.add(row.noticeId);
        }
      }
    }
    const ends = [...new Set(incoming.map((n) => n.applicationEnd).filter((end): end is string => Boolean(end)))];
    for (const endsChunk of chunk(ends)) {
      for (const r of this.db.select({ id: notices.id }).from(notices).where(inArray(notices.applicationEnd, endsChunk)).all()) {
        ids.add(r.id);
      }
    }
    const announcements = [...new Set(incoming.map((n) => n.announcementDate).filter((date): date is string => Boolean(date)))];
    for (const datesChunk of chunk(announcements)) {
      for (const r of this.db.select({ id: notices.id }).from(notices).where(inArray(notices.announcementDate, datesChunk)).all()) {
        ids.add(r.id);
      }
    }
    return this.hydrate([...ids]).filter((existing) => incoming.some((notice) => isSameNotice(existing, notice)));
  }

  /** 병합으로 남은 중복 공고를 지운다. */
  async deleteByIds(ids: string[]): Promise<void> {
    const unique = [...new Set(ids.filter(Boolean))];
    if (unique.length === 0) return;
    this.db.transaction((tx) => {
      for (const idChunk of chunk(unique)) {
        tx.delete(notices).where(inArray(notices.id, idChunk)).run();
      }
    });
  }

  // ---------------------------------------------------------------- hydrate

  private hydrate(ids: string[]): Notice[] {
    if (ids.length === 0) return [];

    const rowsById = new Map<string, typeof notices.$inferSelect>();
    const regionsBy = new Map<string, Array<{ sido: string; sigungu: string }>>();
    const housingBy = new Map<string, string[]>();
    const complexRows: Array<typeof complexes.$inferSelect> = [];
    const unitRows: Array<typeof unitTypes.$inferSelect> = [];
    const sourcesBy = new Map<string, Array<typeof noticeSources.$inferSelect>>();

    for (const part of chunk(ids)) {
      for (const r of this.db.select().from(notices).where(inArray(notices.id, part)).all()) rowsById.set(r.id, r);
      for (const r of this.db.select().from(noticeRegions).where(inArray(noticeRegions.noticeId, part)).all()) {
        (regionsBy.get(r.noticeId) ?? regionsBy.set(r.noticeId, []).get(r.noticeId)!).push(r);
      }
      for (const r of this.db.select().from(noticeHousingTypes).where(inArray(noticeHousingTypes.noticeId, part)).all()) {
        (housingBy.get(r.noticeId) ?? housingBy.set(r.noticeId, []).get(r.noticeId)!).push(r.housingType);
      }
      const cRows = this.db.select().from(complexes).where(inArray(complexes.noticeId, part)).orderBy(asc(complexes.position)).all();
      complexRows.push(...cRows);
      for (const sub of chunk(cRows.map((c) => c.id))) {
        unitRows.push(...this.db.select().from(unitTypes).where(inArray(unitTypes.complexId, sub)).orderBy(asc(unitTypes.position)).all());
      }
      for (const r of this.db.select().from(noticeSources).where(inArray(noticeSources.noticeId, part)).all()) {
        (sourcesBy.get(r.noticeId) ?? sourcesBy.set(r.noticeId, []).get(r.noticeId)!).push(r);
      }
    }

    const unitsByComplex = new Map<string, Complex["units"]>();
    for (const u of unitRows) {
      const list = unitsByComplex.get(u.complexId) ?? [];
      list.push({
        name: u.name,
        exclusiveAreaM2: u.exclusiveAreaM2,
        households: u.households,
        deposit: u.deposit,
        monthlyRent: u.monthlyRent,
      });
      unitsByComplex.set(u.complexId, list);
    }
    const complexesByNotice = new Map<string, Complex[]>();
    for (const c of complexRows) {
      const list = complexesByNotice.get(c.noticeId) ?? [];
      list.push({
        name: c.name,
        address: c.address,
        region: c.sido ? { sido: c.sido as Sido, sigungu: c.sigungu || null } : null,
        housingType: c.housingType as HousingType,
        households: c.households,
        units: unitsByComplex.get(c.id) ?? [],
      });
      complexesByNotice.set(c.noticeId, list);
    }

    const result: Notice[] = [];
    for (const id of ids) {
      const r = rowsById.get(id);
      if (!r) continue;
      result.push({
        id: r.id,
        mergeKey: r.mergeKey,
        title: r.title,
        organization: r.organization,
        supplyType: r.supplyType as SupplyType,
        housingTypes: (housingBy.get(id) ?? []) as HousingType[],
        regions: (regionsBy.get(id) ?? []).map((x) => ({ sido: x.sido as Sido, sigungu: x.sigungu || null })),
        applicationStart: orderDateRange(r.applicationStart, r.applicationEnd).start,
        applicationEnd: orderDateRange(r.applicationStart, r.applicationEnd).end,
        receptionClosed: Boolean(r.receptionClosed),
        announcementDate:
          r.announcementDate &&
          orderDateRange(r.applicationStart, r.applicationEnd).end &&
          r.announcementDate > orderDateRange(r.applicationStart, r.applicationEnd).end!
            ? null
            : r.announcementDate,
        winnerAnnouncementDate: r.winnerAnnouncementDate,
        totalHouseholds: r.totalHouseholds,
        eligibilityText: r.eligibilityText,
        url: r.url,
        complexes: complexesByNotice.get(id) ?? [],
        sources: (sourcesBy.get(id) ?? []).map(
          (s): NoticeSourceRef => ({
            source: s.source as SourceId,
            externalId: s.externalId,
            url: s.url,
            raw: s.rawPayload ? safeParse(s.rawPayload) : null,
            fetchedAt: s.fetchedAt,
          }),
        ),
      });
    }
    return result;
  }

  // ---------------------------------------------------------------- upsert

  async upsertMany(items: Notice[]): Promise<UpsertResult> {
    let inserted = 0;
    let updated = 0;
    const nowIso = new Date().toISOString();

    this.db.transaction((tx) => {
      for (const n of items) {
        const existing = tx.select({ id: notices.id, createdAt: notices.createdAt }).from(notices).where(eq(notices.id, n.id)).get();
        const summary = summarizeUnits(n);
        const values = {
          id: n.id,
          mergeKey: n.mergeKey,
          title: n.title,
          organization: n.organization,
          supplyType: n.supplyType,
          applicationStart: orderDateRange(n.applicationStart, n.applicationEnd).start,
          applicationEnd: orderDateRange(n.applicationStart, n.applicationEnd).end,
          receptionClosed: Boolean(n.receptionClosed),
          announcementDate: n.announcementDate,
          winnerAnnouncementDate: n.winnerAnnouncementDate,
          totalHouseholds: n.totalHouseholds,
          eligibilityText: n.eligibilityText,
          url: n.url,
          minDeposit: summary.minDeposit,
          minMonthlyRent: summary.minMonthlyRent,
          minAreaM2: summary.minAreaM2,
          maxAreaM2: summary.maxAreaM2,
          createdAt: existing?.createdAt ?? nowIso,
          updatedAt: nowIso,
        };
        tx.insert(notices).values(values).onConflictDoUpdate({ target: notices.id, set: values }).run();
        if (existing) updated++;
        else inserted++;

        // 자식 테이블은 통째로 교체
        tx.delete(noticeRegions).where(eq(noticeRegions.noticeId, n.id)).run();
        tx.delete(noticeHousingTypes).where(eq(noticeHousingTypes.noticeId, n.id)).run();
        tx.delete(complexes).where(eq(complexes.noticeId, n.id)).run(); // unit_types 는 cascade
        tx.delete(noticeSources).where(eq(noticeSources.noticeId, n.id)).run();
        for (const s of n.sources) {
          tx.delete(noticeSources).where(and(eq(noticeSources.source, s.source), eq(noticeSources.externalId, s.externalId))).run();
        }

        const regionRows = new Map<string, { noticeId: string; sido: string; sigungu: string }>();
        for (const r of [...n.regions, ...n.complexes.flatMap((c) => (c.region ? [c.region] : []))]) {
          const row = { noticeId: n.id, sido: r.sido, sigungu: r.sigungu ?? "" };
          regionRows.set(`${row.sido}/${row.sigungu}`, row);
        }
        if (regionRows.size > 0) tx.insert(noticeRegions).values([...regionRows.values()]).run();

        const housing = [...new Set(n.housingTypes.concat(n.complexes.map((c) => c.housingType)))];
        if (housing.length > 0) tx.insert(noticeHousingTypes).values(housing.map((h) => ({ noticeId: n.id, housingType: h }))).run();

        n.complexes.forEach((c, ci) => {
          const complexId = `${n.id}:c${ci}`;
          tx.insert(complexes)
            .values({
              id: complexId,
              noticeId: n.id,
              position: ci,
              name: c.name,
              address: c.address,
              sido: c.region?.sido ?? null,
              sigungu: c.region?.sigungu ?? null,
              housingType: c.housingType,
              households: c.households,
            })
            .run();
          if (c.units.length > 0) {
            tx.insert(unitTypes)
              .values(
                c.units.map((u, ui) => ({
                  id: `${complexId}:u${ui}`,
                  complexId,
                  position: ui,
                  name: u.name,
                  exclusiveAreaM2: u.exclusiveAreaM2,
                  households: u.households,
                  deposit: u.deposit,
                  monthlyRent: u.monthlyRent,
                })),
              )
              .run();
          }
        });

        if (n.sources.length > 0) {
          tx.insert(noticeSources)
            .values(
              n.sources.map((s) => ({
                source: s.source,
                externalId: s.externalId,
                noticeId: n.id,
                url: s.url,
                rawPayload: s.raw === undefined || s.raw === null ? null : JSON.stringify(s.raw),
                fetchedAt: s.fetchedAt,
              })),
            )
            .run();
        }
      }
    });

    return { inserted, updated };
  }

  /** 이번 수집에 없는 게시판 공고 중 마감일이 비어 있는 건을 어제 날짜로 닫는다. */
  async closeUndatedMissing(source: SourceId, keepExternalIds: readonly string[], today: IsoDate): Promise<number> {
    const keep = new Set(keepExternalIds);
    const rows = this.db
      .select({
        id: notices.id,
        applicationEnd: notices.applicationEnd,
        externalId: noticeSources.externalId,
      })
      .from(notices)
      .innerJoin(noticeSources, eq(noticeSources.noticeId, notices.id))
      .where(and(eq(noticeSources.source, source), isNull(notices.applicationEnd)))
      .all();
    const keptNoticeIds = new Set(rows.filter((row) => keep.has(row.externalId)).map((row) => row.id));
    const staleIds = [
      ...new Set(rows.filter((row) => !keep.has(row.externalId) && !keptNoticeIds.has(row.id)).map((row) => row.id)),
    ];
    if (staleIds.length === 0) return 0;
    const end = shiftDays(today, -1);
    const nowIso = new Date().toISOString();
    this.db.transaction((tx) => {
      for (const id of staleIds) {
        tx.update(notices).set({ applicationEnd: end, updatedAt: nowIso }).where(eq(notices.id, id)).run();
      }
    });
    return staleIds.length;
  }

  /** 출처가 이 소스뿐인 무날짜 공고 중 목록에서 사라진 건을 어제 날짜로 닫는다. */
  async closeUndatedExclusive(source: SourceId, keepExternalIds: readonly string[], today: IsoDate): Promise<number> {
    const keep = new Set(keepExternalIds);
    const rows = this.db
      .select({ id: notices.id, start: notices.applicationStart, source: noticeSources.source, externalId: noticeSources.externalId })
      .from(notices)
      .innerJoin(noticeSources, eq(noticeSources.noticeId, notices.id))
      .where(isNull(notices.applicationEnd))
      .all();
    const protectedIds = new Set(rows.filter((row) => row.source !== source || keep.has(row.externalId)).map((row) => row.id));
    const stale = new Map(rows.filter((row) => !protectedIds.has(row.id)).map((row) => [row.id, row.start]));
    if (stale.size === 0) return 0;
    const end = shiftDays(today, -1);
    const nowIso = new Date().toISOString();
    this.db.transaction((tx) => {
      for (const [id, start] of stale) {
        // 시작일이 어제보다 늦으면 뒤집혀 다시 열리므로 시작일을 비운다.
        tx.update(notices)
          .set({ applicationStart: start && start > end ? null : start, applicationEnd: end, updatedAt: nowIso })
          .where(eq(notices.id, id))
          .run();
      }
    });
    return stale.size;
  }

  /** 수집 범위 밖의 공고까지 저장된 원본·제목으로 공급유형과 지역을 고친다. */
  async repairClassification(): Promise<number> {
    const ids = this.db.select({ id: notices.id }).from(notices).all().map((row) => row.id);
    const changed = this.hydrate(ids).flatMap((before) => {
      let after = normalizeCatalogClassification(before);
      for (const source of before.sources) {
        const excerpt = (source.raw as { excerpt?: unknown } | null)?.excerpt;
        const fixed = typeof excerpt === "string" ? repairSwappedPeriod(before.applicationStart, before.applicationEnd, excerpt) : null;
        if (fixed) after = { ...after, applicationStart: fixed.start, applicationEnd: fixed.end };
      }
      return after !== before && classificationChanged(before, after) ? [after] : [];
    });
    if (changed.length === 0) return 0;
    const nowIso = new Date().toISOString();
    this.db.transaction((tx) => {
      for (const n of changed) {
        tx.update(notices).set({ supplyType: n.supplyType, eligibilityText: n.eligibilityText, applicationStart: n.applicationStart, applicationEnd: n.applicationEnd, updatedAt: nowIso }).where(eq(notices.id, n.id)).run();
        tx.delete(noticeRegions).where(eq(noticeRegions.noticeId, n.id)).run();
        const regionRows = new Map<string, { noticeId: string; sido: string; sigungu: string }>();
        for (const r of [...n.regions, ...n.complexes.flatMap((c) => (c.region ? [c.region] : []))]) {
          const row = { noticeId: n.id, sido: r.sido, sigungu: r.sigungu ?? "" };
          regionRows.set(`${row.sido}/${row.sigungu}`, row);
        }
        if (regionRows.size > 0) tx.insert(noticeRegions).values([...regionRows.values()]).run();
        n.complexes.forEach((c, position) => {
          tx.update(complexes)
            .set({ sido: c.region?.sido ?? null, sigungu: c.region?.sigungu ?? null })
            .where(and(eq(complexes.noticeId, n.id), eq(complexes.position, position)))
            .run();
        });
      }
    });
    return changed.length;
  }

  /** 지역이 비어 있는 LH 공고에 저장된 CNP_CD_NM 을 표준 시·도로 채운다. */
  async backfillLhRegions(): Promise<number> {
    const rows = this.db
      .select({
        id: notices.id,
        title: notices.title,
        rawPayload: noticeSources.rawPayload,
      })
      .from(notices)
      .innerJoin(noticeSources, eq(noticeSources.noticeId, notices.id))
      .where(
        and(
          eq(noticeSources.source, "lh"),
          notExists(this.db.select({ one: sql`1` }).from(noticeRegions).where(eq(noticeRegions.noticeId, notices.id))),
        ),
      )
      .all();
    const filled = new Map<string, Array<{ sido: string; sigungu: string }>>();
    for (const row of rows) {
      const raw = row.rawPayload ? safeParse(row.rawPayload) : null;
      if (!isRecord(raw)) continue;
      const sidos = resolveSidos(str(raw, "CNP_CD_NM"), row.title);
      if (sidos.length === 0) continue;
      filled.set(
        row.id,
        sidos.map((sido) => ({ sido, sigungu: "" })),
      );
    }
    if (filled.size === 0) return 0;
    this.db.transaction((tx) => {
      for (const [noticeId, regions] of filled) {
        tx.insert(noticeRegions)
          .values(regions.map((region) => ({ noticeId, sido: region.sido, sigungu: region.sigungu })))
          .run();
      }
    });
    return filled.size;
  }

  /** 이번 수집에 없고, 같은 제목의 새 공고가 있으면 이전 공고를 어제 마감으로 닫는다. */
  async closeSupersededMissing(source: SourceId, keepExternalIds: readonly string[], today: IsoDate): Promise<number> {
    const keep = new Set(keepExternalIds);
    const rows = this.db
      .select({
        id: notices.id,
        title: notices.title,
        organization: notices.organization,
        applicationEnd: notices.applicationEnd,
        externalId: noticeSources.externalId,
      })
      .from(notices)
      .innerJoin(noticeSources, eq(noticeSources.noticeId, notices.id))
      .where(eq(noticeSources.source, source))
      .all();
    const keptTitles = new Set(
      rows.filter((row) => keep.has(row.externalId)).map((row) => `${normalizeTitle(row.title)}|${normalizeOrganization(row.organization)}`),
    );
    const keptNoticeIds = new Set(rows.filter((row) => keep.has(row.externalId)).map((row) => row.id));
    const staleIds = [
      ...new Set(
        rows
          .filter((row) => !keep.has(row.externalId))
          .filter((row) => !keptNoticeIds.has(row.id))
          .filter((row) => !row.applicationEnd || row.applicationEnd >= today)
          .filter((row) => keptTitles.has(`${normalizeTitle(row.title)}|${normalizeOrganization(row.organization)}`))
          .map((row) => row.id),
      ),
    ];
    if (staleIds.length === 0) return 0;
    const end = shiftDays(today, -1);
    const nowIso = new Date().toISOString();
    this.db.transaction((tx) => {
      for (const id of staleIds) {
        tx.update(notices).set({ applicationEnd: end, updatedAt: nowIso }).where(eq(notices.id, id)).run();
      }
    });
    return staleIds.length;
  }

  /** 아직 접수·예정이거나 최근에 닫힌 LH, 그리고 마이홈 LH 원문 상세 주소를 반환한다. */
  async listLhStatusTargets(today: IsoDate): Promise<Array<{ id: string; urls: string[] }>> {
    const rows = this.db
      .select({
        id: notices.id,
        url: notices.url,
        sourceUrl: noticeSources.url,
      })
      .from(notices)
      .innerJoin(noticeSources, eq(noticeSources.noticeId, notices.id))
      .where(
        or(
          isNull(notices.applicationEnd),
          gte(notices.applicationEnd, shiftDays(today, -LH_RECHECK_DAYS)),
          exists(
            this.db
              .select({ one: sql`1` })
              .from(noticeSources)
              .where(and(eq(noticeSources.noticeId, notices.id), eq(noticeSources.source, "myhome"))),
          ),
        ),
      )
      .all();
    const byId = new Map<string, Set<string>>();
    for (const row of rows) {
      for (const url of [row.sourceUrl, row.url]) {
        if (!isLhApplyUrl(url)) continue;
        const urls = byId.get(row.id) ?? new Set<string>();
        urls.add(url);
        byId.set(row.id, urls);
      }
    }
    return [...byId.entries()].map(([id, urls]) => ({ id, urls: [...urls] }));
  }

  /** 마이홈 날짜를 공식 원문으로 보정할 열린 공고를 반환한다. */
  async listOfficialPeriodTargets(today: IsoDate): Promise<Array<{ id: string; title: string; urls: string[] }>> {
    const rows = this.db
      .select({
        id: notices.id,
        title: notices.title,
        url: notices.url,
        source: noticeSources.source,
        sourceUrl: noticeSources.url,
        rawPayload: noticeSources.rawPayload,
      })
      .from(notices)
      .innerJoin(noticeSources, eq(noticeSources.noticeId, notices.id))
      .where(or(isNull(notices.applicationEnd), gte(notices.applicationEnd, today)))
      .all();
    const grouped = new Map<string, { title: string; urls: Set<string>; hasMyhome: boolean; hasLhUrl: boolean }>();
    for (const row of rows) {
      const current = grouped.get(row.id) ?? { title: row.title, urls: new Set<string>(), hasMyhome: false, hasLhUrl: false };
      if (row.source === "myhome") current.hasMyhome = true;
      for (const url of [row.url, row.sourceUrl, row.rawPayload ? agencyUrlFromRaw(safeParse(row.rawPayload)) : null]) {
        if (!url) continue;
        current.urls.add(url);
        if (isLhApplyUrl(url)) current.hasLhUrl = true;
      }
      grouped.set(row.id, current);
    }
    return [...grouped.entries()]
      .filter(([, value]) => value.hasMyhome && !value.hasLhUrl && value.urls.size > 0)
      .map(([id, value]) => ({ id, title: value.title, urls: [...value.urls] }));
  }

  /** 공식 원문 접수 기간으로 저장된 날짜를 고친다. */
  async applyOfficialPeriod(id: string, start: IsoDate | null, end: IsoDate | null): Promise<void> {
    const ordered = orderDateRange(start, end);
    this.db
      .update(notices)
      .set({
        applicationStart: ordered.start,
        applicationEnd: ordered.end,
        updatedAt: new Date().toISOString(),
      })
      .where(eq(notices.id, id))
      .run();
  }

  /** 공식 원문 당첨자 발표일로 저장된 날짜를 고친다. */
  async applyOfficialWinnerDate(id: string, date: IsoDate | null): Promise<void> {
    this.db
      .update(notices)
      .set({
        winnerAnnouncementDate: date,
        updatedAt: new Date().toISOString(),
      })
      .where(eq(notices.id, id))
      .run();
  }

  /** 지정한 공고를 공식 마감으로 표시한다. 접수 마감일은 그대로 둔다. */
  async closeNoticeIds(ids: readonly string[], _today: IsoDate): Promise<number> {
    const unique = [...new Set(ids.filter(Boolean))];
    if (unique.length === 0) return 0;
    const nowIso = new Date().toISOString();
    this.db.transaction((tx) => {
      for (const id of unique) {
        tx.update(notices).set({ receptionClosed: true, updatedAt: nowIso }).where(eq(notices.id, id)).run();
      }
    });
    return unique.length;
  }

  /** 공식 원문이 다시 열린 공고의 공식 마감 표시를 해제한다. */
  async reopenNoticeIds(ids: readonly string[]): Promise<number> {
    const unique = [...new Set(ids.filter(Boolean))];
    if (unique.length === 0) return 0;
    const nowIso = new Date().toISOString();
    this.db.transaction((tx) => {
      for (const id of unique) {
        tx.update(notices).set({ receptionClosed: false, updatedAt: nowIso }).where(eq(notices.id, id)).run();
      }
    });
    return unique.length;
  }
}

function shiftDays(date: IsoDate, days: number): IsoDate {
  const d = new Date(`${date}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

/** raw JSON 파싱 실패 시 원문 문자열을 반환 */
function safeParse(text: string): unknown {
  try {
    return JSON.parse(text);
  } catch {
    return text;
  }
}

