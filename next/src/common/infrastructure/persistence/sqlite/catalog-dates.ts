import { and, asc, sql, type AnyColumn, type SQL } from "drizzle-orm";
import type { IsoDate } from "@/common/domain/date";

type DateCol = AnyColumn | SQL;

/** 시작이 끝보다 뒤면 시작을 뒤로 본다. */
export function orderedStartSql(start: DateCol, end: DateCol): SQL {
  return sql`CASE WHEN ${start} IS NOT NULL AND ${end} IS NOT NULL AND ${start} > ${end} THEN ${end} ELSE ${start} END`;
}

/** 시작이 끝보다 뒤면 끝을 앞으로 본다. */
export function orderedEndSql(start: DateCol, end: DateCol): SQL {
  return sql`CASE WHEN ${start} IS NOT NULL AND ${end} IS NOT NULL AND ${start} > ${end} THEN ${start} ELSE ${end} END`;
}

/** 공개 목록 상태 조건을 접수 기간 순서로 맞춘다. */
export function catalogStatusConds(
  statuses: readonly string[],
  startCol: DateCol,
  endCol: DateCol,
  today: IsoDate,
  closedCol?: DateCol,
): SQL[] {
  const start = orderedStartSql(startCol, endCol);
  const end = orderedEndSql(startCol, endCol);
  const officiallyClosed = closedCol ? sql`${closedCol} = 1` : sql`0`;
  const notOfficiallyClosed = closedCol ? sql`(${closedCol} IS NULL OR ${closedCol} = 0)` : sql`1`;
  const out: SQL[] = [];
  for (const status of statuses) {
    if (status === "open") {
      out.push(
        and(
          notOfficiallyClosed,
          sql`(${start} IS NULL OR ${start} <= ${today})`,
          sql`(${end} IS NULL OR ${end} >= ${today})`,
        )!,
      );
    } else if (status === "upcoming") {
      out.push(
        and(
          notOfficiallyClosed,
          sql`${start} IS NOT NULL`,
          sql`${start} > ${today}`,
          sql`(${end} IS NULL OR ${end} >= ${today})`,
        )!,
      );
    } else {
      out.push(sql`(${officiallyClosed} OR (${end} IS NOT NULL AND ${end} < ${today}))`);
    }
  }
  return out;
}

/** 마감을 뒤로 두고, 그다음 마감 임박순. */
export function deadlineOrderBy(
  startCol: DateCol,
  endCol: DateCol,
  idCol: DateCol,
  today: IsoDate,
  closedCol?: DateCol,
): SQL[] {
  const end = orderedEndSql(startCol, endCol);
  const closed = closedCol
    ? sql`CASE WHEN ${closedCol} = 1 OR (${end} IS NOT NULL AND ${end} < ${today}) THEN 1 ELSE 0 END`
    : sql`CASE WHEN ${end} IS NOT NULL AND ${end} < ${today} THEN 1 ELSE 0 END`;
  return [closed, sql`${end} IS NULL`, sql`${end} ASC`, asc(idCol)];
}
