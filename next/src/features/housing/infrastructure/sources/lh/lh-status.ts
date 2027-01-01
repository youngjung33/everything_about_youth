import { parseIsoDate, type IsoDate } from "@/common/domain/date";
import {
  extractApplicationPeriod,
  htmlToPlain,
  unionApplicationPeriods,
} from "@/features/housing/infrastructure/sources/crawlers/board-text";

/** LH 청약플러스 상세 HTML 에서 공식 공고상태를 읽는다. */
export function parseLhOfficialStatus(html: string): string | null {
  const text = html.replace(/<[^>]+>/g, " ");
  const match = text.match(/공고상태\s*(접수마감|당첨자발표|계약마감|공고중|접수중|정정공고중)/);
  return match?.[1] ?? null;
}

/** LH 가 날짜 없음을 9999 로 적은 값이면 true. */
export function isLhSentinelDate(date: IsoDate | null): boolean {
  return Boolean(date && date >= "2099-01-01");
}

/** LH 날짜를 읽고 9999 같은 빈 값은 버린다. */
function parseLhDate(value: string | null | undefined): IsoDate | null {
  const date = parseIsoDate(value);
  return isLhSentinelDate(date) ? null : date;
}

/** LH 청약플러스 상세 HTML 에서 공식 당첨자발표일을 읽는다. 없거나 9999 이면 null. */
export function parseLhWinnerAnnouncementDate(html: string): IsoDate | null {
  const found = readLhWinnerAnnouncementDate(html);
  return found.date;
}

/** 당첨자발표일 라벨이 있었는지와 실제 날짜를 함께 읽는다. */
export function readLhWinnerAnnouncementDate(html: string): { found: boolean; date: IsoDate | null } {
  const text = html.replace(/<[^>]+>/g, " ");
  const match = text.match(/당첨자발표일(?:자)?\s*[:：]?\s*(\d{4}\s*[.\-/년]\s*\d{1,2}\s*[.\-/월]\s*\d{1,2})/);
  if (!match) return { found: false, date: null };
  return { found: true, date: parseLhDate(match[1]) };
}

const LH_SCHEDULE_RANGE =
  /(\d{4}\s*[.\-/년]\s*\d{1,2}\s*[.\-/월]\s*\d{1,2})(?:\s+\d{1,2}:\d{2})?\s*[~∼～]\s*(\d{4}\s*[.\-/년]\s*\d{1,2}\s*[.\-/월]\s*\d{1,2})/g;

/** LH 공급일정 표의 신청일시에서 가장 이른 시작과 가장 늦은 마감을 읽는다. */
export function parseLhSupplySchedule(html: string): { start: IsoDate | null; end: IsoDate | null } {
  const text = htmlToPlain(html);
  const idx = text.search(/신청일시/);
  if (idx < 0) return { start: null, end: null };
  const slice = text.slice(idx, idx + 1600);
  const stop = /당첨자\s*발표|서류제출|계약체결|접수처/.exec(slice);
  const window = stop?.index !== undefined ? slice.slice(0, stop.index) : slice;
  const starts: IsoDate[] = [];
  const ends: IsoDate[] = [];
  for (const match of window.matchAll(LH_SCHEDULE_RANGE)) {
    const start = parseLhDate(match[1]);
    const end = parseLhDate(match[2]);
    if (start) starts.push(start);
    if (end) ends.push(end);
  }
  starts.sort();
  ends.sort();
  return { start: starts[0] ?? null, end: ends[ends.length - 1] ?? null };
}

/** LH 상세 HTML 에서 공식 접수 기간을 읽는다. 스크립트 값·본문 라벨·공급일정 신청일시·상세 마감일을 합친다. */
export function parseLhApplicationPeriod(html: string): { start: IsoDate | null; end: IsoDate | null } {
  const script = {
    start: parseLhDate(html.match(/var sbscAcpStDt\s*=\s*'([^']*)'/)?.[1]),
    end: parseLhDate(html.match(/var sbscAcpClsgDt\s*=\s*'([^']*)'/)?.[1]),
  };
  const labeled = extractApplicationPeriod(htmlToPlain(html));
  const schedule = parseLhSupplySchedule(html);
  const deadline = parseLhDate(html.replace(/<[^>]+>/g, " ").match(/마감일\s*(\d{4}\s*[.\-/년]\s*\d{1,2}\s*[.\-/월]\s*\d{1,2})/)?.[1]);
  return unionApplicationPeriods([
    script,
    {
      start: isLhSentinelDate(labeled.start) ? null : labeled.start,
      end: isLhSentinelDate(labeled.end) ? null : labeled.end,
    },
    schedule,
    { start: null, end: deadline },
  ]);
}

/** 공식 상세가 접수마감·발표·계약마감이면 true. 상태를 못 읽으면 false. */
export function isLhOfficiallyClosed(html: string): boolean {
  const status = parseLhOfficialStatus(html);
  return status === "접수마감" || status === "당첨자발표" || status === "계약마감";
}
