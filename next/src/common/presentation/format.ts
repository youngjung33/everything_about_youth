import { orderDateRange, type IsoDate } from "@/common/domain/date";

/** 원 → "4억 7,550만원", "500만원", "12만원" */
export function formatWon(won: number | null | undefined): string {
  if (won === null || won === undefined) return "-";
  if (won === 0) return "0원";
  // 1만원 미만은 반올림하지 않고 그대로 보여준다. (5,000원이 "1만원"이 되면 안 된다)
  if (Math.abs(won) < 10_000) return `${won.toLocaleString("ko-KR")}원`;
  // 만원 단위로 먼저 반올림한 뒤 억/만을 나눠야 "10,000만원" 같은 표기가 생기지 않는다.
  const totalMan = Math.round(won / 10_000);
  const eok = Math.floor(totalMan / 10_000);
  const man = totalMan % 10_000;
  const parts: string[] = [];
  if (eok > 0) parts.push(`${eok.toLocaleString("ko-KR")}억`);
  if (man > 0) parts.push(`${man.toLocaleString("ko-KR")}만`);
  return `${parts.join(" ")}원`;
}

/** 최소·최대를 한 줄로 포맷. 둘 다 없으면 "-". */
export function formatRange<T>(min: T | null, max: T | null, fmt: (v: T) => string): string {
  if (min === null && max === null) return "-";
  if (min === null || max === null || min === max) return fmt((min ?? max) as T);
  return `${fmt(min)} ~ ${fmt(max)}`;
}

/** 전용면적(㎡). null 이면 "-". */
export function formatArea(m2: number | null): string {
  return m2 === null ? "-" : `${Number.isInteger(m2) ? m2 : m2.toFixed(2).replace(/\.?0+$/, "")}㎡`;
}

/** ISO 날짜를 "YYYY.MM.DD" 로 표시. */
export function formatDate(date: IsoDate | null): string {
  return date ? date.replaceAll("-", ".") : "-";
}

/** 신청·모집 기간. 시작·종료가 모두 없으면 "마감일 없음"(앱과 같음). 상시는 일정 화면에서만 말한다. */
export function formatPeriod(start: IsoDate | null, end: IsoDate | null): string {
  const ordered = start && end && start > end ? { start: end, end: start } : { start, end };
  if (!ordered.start && !ordered.end) return "마감일 없음";
  if (ordered.start && ordered.end && ordered.start === ordered.end) return formatDate(ordered.start);
  if (!ordered.start) return `~ ${formatDate(ordered.end)}`;
  if (!ordered.end) return `${formatDate(ordered.start)} ~`;
  return `${formatDate(ordered.start)} ~ ${formatDate(ordered.end)}`;
}

/** API·화면에 내릴 요약. 비어 있으면 그대로 둔다. */
export function displaySummary(text: string | null): string | null {
  if (text == null) return text;
  return stripMarkdown(text);
}

/** 목록·상세 요약에서 마크다운 기호를 걷어 낸다. */
export function stripMarkdown(text: string): string {
  return text
    .replace(/\*\*([^*]+)\*\*/g, "$1")
    .replace(/__([^_]+)__/g, "$1")
    .replace(/`([^`]+)`/g, "$1")
    .replace(/\[([^\]]+)\]\([^)]+\)/g, "$1")
    .replace(/^#{1,6}\s+/gm, "")
    .trim();
}

function dayDiff(from: IsoDate, to: IsoDate): number {
  return Math.round((Date.parse(`${to}T00:00:00Z`) - Date.parse(`${from}T00:00:00Z`)) / 86_400_000);
}

/** 마감/시작까지 남은 일수 라벨 */
export function formatDday(start: IsoDate | null, end: IsoDate | null, today: IsoDate): string | null {
  const ordered = orderDateRange(start, end);
  if (ordered.end && ordered.end < today) return "마감";
  if (ordered.start && ordered.start > today) return `D-${dayDiff(today, ordered.start)} 시작`;
  if (!ordered.end) return null;
  start = ordered.start;
  end = ordered.end;
  const d = dayDiff(today, end);
  return d === 0 ? "오늘 마감" : `D-${d}`;
}

