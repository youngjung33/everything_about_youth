/**
 * 공고 접수 마감일을 캘린더에 넣는 주소·파일.
 * Google 캘린더 하루짜리 일정은 끝 날짜가 다음날(배타)이다.
 */
import { buildCalendarEventDetails } from "@/common/domain/calendar-event-details";

/** 마감일을 Google 캘린더에 넣는 주소. */
export function googleCalendarDeadlineUrl(input: {
  title: string; // 일정 제목에 넣을 공고명
  applicationEnd: string | null; // 접수 마감일 YYYY-MM-DD. 없으면 링크를 만들지 않는다
  bodyExcerpt?: string | null; // 캘린더 본문에 넣을 공고 요약
  url: string | null; // 기관 공고 주소
}): string | null {
  const ymd = compactYmd(input.applicationEnd);
  if (!ymd) return null;
  const next = nextYmd(input.applicationEnd!);
  if (!next) return null;
  const params = new URLSearchParams({
    action: "TEMPLATE",
    text: `접수 마감 · ${input.title}`,
    dates: `${ymd}/${next}`,
  });
  const details = buildCalendarEventDetails(input.bodyExcerpt, input.url);
  if (details) params.set("details", details);
  return `https://calendar.google.com/calendar/render?${params.toString()}`;
}

/** 캘린더 앱이 여는 ICS (하루 종일, 아시아/서울). 접수 마감일이 없으면 null */
export function deadlineIcs(input: {
  noticeId: string; // ICS UID 에 넣을 공고 id
  title: string; // 일정 제목에 넣을 공고명
  applicationEnd: string | null; // 접수 마감일 YYYY-MM-DD. 없으면 ICS 를 만들지 않는다
  bodyExcerpt?: string | null; // 캘린더 본문에 넣을 공고 요약
  url: string | null; // 기관 공고 주소
  now: Date; // ICS DTSTAMP 시각
}): string | null {
  const ymd = compactYmd(input.applicationEnd);
  if (!ymd) return null;
  const next = nextYmd(input.applicationEnd!);
  if (!next) return null;
  const stamp = compactStamp(input.now);
  const uid = `housing-${icsEscape(input.noticeId)}-deadline@everythingaboutyouth`;
  const summary = icsEscape(`접수 마감 · ${input.title}`);
  const description = buildCalendarEventDetails(input.bodyExcerpt, input.url);
  const lines = [
    "BEGIN:VCALENDAR",
    "VERSION:2.0",
    "PRODID:-//청년의 모든 것//임대주택//KO",
    "CALSCALE:GREGORIAN",
    "METHOD:PUBLISH",
    "BEGIN:VEVENT",
    `UID:${uid}`,
    `DTSTAMP:${stamp}`,
    `DTSTART;VALUE=DATE:${ymd}`,
    `DTEND;VALUE=DATE:${next}`,
    `SUMMARY:${summary}`,
    ...(description ? [`DESCRIPTION:${icsEscape(description)}`] : []),
    ...(input.url ? [`URL:${input.url}`] : []),
    "END:VEVENT",
    "END:VCALENDAR",
  ];
  return `${lines.join("\r\n")}\r\n`;
}

/** YYYY-MM-DD 를 ICS 날짜 YYYYMMDD 로 바꾼다. */
function compactYmd(isoDate: string | null): string | null {
  if (!isoDate || !/^\d{4}-\d{2}-\d{2}$/.test(isoDate)) return null;
  return isoDate.replaceAll("-", "");
}

/** 다음 날 YYYY-MM-DD. */
function nextYmd(isoDate: string): string | null {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(isoDate);
  if (!match) return null;
  const date = new Date(Date.UTC(Number(match[1]), Number(match[2]) - 1, Number(match[3]) + 1));
  const y = date.getUTCFullYear();
  const m = String(date.getUTCMonth() + 1).padStart(2, "0");
  const d = String(date.getUTCDate()).padStart(2, "0");
  return `${y}${m}${d}`;
}

/** 시각을 ICS 타임스탬프로 바꾼다. */
function compactStamp(now: Date): string {
  const iso = now.toISOString().replace(/[-:]/g, "");
  return `${iso.slice(0, 8)}T${iso.slice(9, 15)}Z`;
}

/** ICS 본문 특수문자를 이스케이프한다. */
function icsEscape(value: string): string {
  return value.replace(/\\/g, "\\\\").replace(/\r?\n/g, "\\n").replace(/,/g, "\\,").replace(/;/g, "\\;");
}
