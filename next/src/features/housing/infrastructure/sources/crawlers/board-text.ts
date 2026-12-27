import { orderDateRange, parseIsoDate, type IsoDate } from "@/common/domain/date";
import { stripBoardChrome } from "@/features/housing/domain/catalog-text";

const FULL_DATE = /(\d{4})\s*[.\-/년]\s*(\d{1,2})\s*[.\-/월]\s*(\d{1,2})/;
const SHORT_YEAR_DATE = /(?<!\d)(\d{2})\s*[.\-/년]\s*(\d{1,2})\s*[.\-/월]\s*(\d{1,2})/;
const PARTIAL_DATE = /(\d{1,2})\s*[.월/]\s*(\d{1,2})/;
const DAY_ONLY = /(\d{1,2})\s*일/;

const PERIOD_LABELS = [
  "온라인접수기간",
  "접수처 운영기간",
  "접수처운영기간",
  "접수기간",
  "신청기간",
  "접수 기간",
  "신청 기간",
  "청약접수",
  "신청접수",
  "접수일정",
  "접수 일정",
  "모집기간",
  "접수일",
  "청약신청 일정",
  "청약신청일정",
  "인터넷 청약",
  "인터넷청약",
  "신청일정",
  "모집일정",
  "서류접수",
];

/** 연속 공백을 한 칸으로 */
export function compactText(text: string): string {
  return text.replace(/\s+/g, " ").trim();
}

/** HTML 엔티티를 글자로 되돌린다. */
export function decodeHtml(text: string): string {
  return text
    .replace(/&nbsp;/gi, " ")
    .replace(/&amp;/gi, "&")
    .replace(/&lt;/gi, "<")
    .replace(/&gt;/gi, ">")
    .replace(/&quot;/gi, '"')
    .replace(/&#39;/g, "'")
    .replace(/&#x([0-9a-f]+);/gi, (_, hex: string) => String.fromCharCode(Number.parseInt(hex, 16)))
    .replace(/&#(\d+);/g, (_, dec: string) => String.fromCharCode(Number(dec)));
}

/** 태그·스크립트를 걷어 본문 글자만 남긴다. */
export function htmlToPlain(html: string): string {
  return compactText(
    decodeHtml(
      html
        .replace(/<script[\s\S]*?<\/script>/gi, " ")
        .replace(/<style[\s\S]*?<\/style>/gi, " ")
        .replace(/<[^>]+>/g, " "),
    ),
  );
}

function dateIsSince(text: string, end: number): boolean {
  let rest = text.slice(end).trimStart();
  if (rest.startsWith("일")) rest = rest.slice(1).trimStart();
  return rest.startsWith("이후");
}

function firstPeriodDate(segment: string): { start: number; end: number; iso: IsoDate } | null {
  const full = FULL_DATE.exec(segment);
  const short = SHORT_YEAR_DATE.exec(segment);
  const useShort = full == null || (short != null && short.index < full.index);
  const match = useShort ? short : full;
  if (!match || match.index === undefined) return null;
  if (dateIsSince(segment, match.index + match[0].length)) {
    const rest = segment.slice(match.index + match[0].length);
    const next = firstPeriodDate(rest);
    if (!next) return null;
    return { start: match.index + match[0].length + next.start, end: match.index + match[0].length + next.end, iso: next.iso };
  }
  const iso = useShort
    ? parseIsoDate(`20${match[1]}-${match[2]}-${match[3]}`)
    : parseIsoDate(match[0]);
  if (!iso) return null;
  return { start: match.index, end: match.index + match[0].length, iso };
}

function extendScheduleEnd(
  body: string,
  idx: number,
  period: { start: IsoDate | null; end: IsoDate | null },
): { start: IsoDate | null; end: IsoDate | null } {
  const slice = body.slice(idx);
  const stop = /서류심사|자격심사|당첨자|합격자발표|대상자발표|입주자\s*발표|입주가능일|주택개방|서류접수\s*결과/.exec(slice);
  const window = stop ? slice.slice(0, stop.index) : slice.slice(0, 420);
  if (period.end == null) return period;
  let latest = period.end;
  const dates = window.matchAll(new RegExp(FULL_DATE.source, "g"));
  for (const match of dates) {
    if (match.index === undefined) continue;
    if (dateIsSince(window, match.index + match[0].length)) continue;
    const date = parseIsoDate(match[0]);
    if (!date) continue;
    if (latest == null || date > latest) latest = date;
  }
  return orderDateRange(period.start, latest);
}

/** 신청 기간 창에서 서류·발표 일정은 잘라 낸다. 서류접수 라벨 자체는 그대로 둔다. */
function clipBeforeDocumentSchedule(segment: string, label: string): string {
  if (label === "서류접수" || label.includes("서류접수")) return segment;
  const stop = /서류제출대상자|서류제출|서류\s*제출|서류접수|당첨자?\s*발표|합격자발표/.exec(segment);
  return stop?.index !== undefined ? segment.slice(0, stop.index) : segment;
}

/** 운영시간 `09:00~17:30` 의 물결표는 날짜 기간 구분자가 아니다. */
function findDateRangeSep(rest: string): number {
  const window = rest.slice(0, 40);
  const pattern = /[~∼～]/g;
  let match: RegExpExecArray | null;
  while ((match = pattern.exec(window))) {
    const sep = match.index;
    const around = rest.slice(Math.max(0, sep - 8), sep + 10);
    if (/\d{1,2}:\d{2}\s*[~∼～]\s*\d{1,2}:\d{2}/.test(around)) continue;
    return sep;
  }
  return -1;
}

/** 본문에 신청 접수 라벨이 따로 있으면 true. 서류접수기간 안의 접수기간은 제외한다. */
function hasPrimaryApplicationPeriodLabel(body: string): boolean {
  return PERIOD_LABELS.filter((label) => label !== "서류접수" && !isSchedulePeriodLabel(label)).some(
    (label) => findPeriodLabel(body, label, 0) >= 0,
  );
}

function periodAfterLabel(body: string, idx: number, label: string): { start: IsoDate | null; end: IsoDate | null } {
  const schedule = label.includes("일정") || label.includes("청약신청") || label.includes("청약");
  const window = schedule ? 420 : 220;
  const segment = clipBeforeDocumentSchedule(body.slice(idx + label.length, idx + label.length + window), label);
  const m1 = firstPeriodDate(segment);
  const maxStart = schedule || label === "모집일정" || label === "서류접수" ? 180 : 40;
  if (!m1 || m1.start > maxStart) return { start: null, end: null };
  const start = m1.iso;
  const rest = segment.slice(m1.end);
  const sep = findDateRangeSep(rest);
  let end: IsoDate | null = start;
  if (sep >= 0) {
    end = null;
    const afterSep = rest.slice(sep + 1, sep + 81);
    const full = FULL_DATE.exec(afterSep);
    if (full && full.index !== undefined && full.index < 20 && !dateIsSince(afterSep, full.index + full[0].length)) {
      end = parseIsoDate(full[0]);
    } else {
      const short = SHORT_YEAR_DATE.exec(afterSep);
      if (short && short.index !== undefined && short.index < 20 && !dateIsSince(afterSep, short.index + short[0].length)) {
        end = parseIsoDate(`20${short[1]}-${short[2]}-${short[3]}`);
      } else {
        const [sy, sm] = start.split("-").map(Number) as [number, number];
        const partial = PARTIAL_DATE.exec(afterSep);
        if (partial && partial.index !== undefined && partial.index < 12) {
          const month = Number(partial[1]);
          const day = Number(partial[2]);
          const year = month < sm ? sy + 1 : sy;
          end = parseIsoDate(`${year}-${month}-${day}`);
        } else {
          const dayOnly = DAY_ONLY.exec(afterSep);
          if (dayOnly && dayOnly.index !== undefined && dayOnly.index < 8) {
            end = parseIsoDate(`${sy}-${sm}-${Number(dayOnly[1])}`);
          }
        }
      }
    }
  }
  const ordered = orderDateRange(start, end);
  const withSchedule = !schedule || ordered.end == null ? ordered : extendScheduleEnd(body, idx, ordered);
  if (label !== "신청접수" || withSchedule.start == null) return withSchedule;
  return expandLabeledDates(body, idx, withSchedule);
}

/** 라벨이 더 긴 단어의 일부이면 건너뛴다. 예: 서류접수기간 안의 접수기간. */
function findPeriodLabel(body: string, label: string, from: number): number {
  let idx = from;
  while (true) {
    idx = body.indexOf(label, idx);
    if (idx < 0) return -1;
    if ((label === "접수기간" || label === "접수일") && idx >= 2 && body.slice(idx - 2, idx) === "서류") {
      idx += label.length;
      continue;
    }
    return idx;
  }
}

/** 라벨이 붙은 접수 기간을 모두 모은다. */
function collectLabeledPeriods(
  body: string,
  labels: readonly string[],
): Array<{ start: IsoDate | null; end: IsoDate | null }> {
  const periods: Array<{ start: IsoDate | null; end: IsoDate | null }> = [];
  for (const label of labels) {
    let from = 0;
    while (true) {
      const idx = findPeriodLabel(body, label, from);
      if (idx < 0) break;
      from = idx + label.length;
      const afterLabel = body.slice(from, from + 8).trimStart();
      if (afterLabel.includes("결과")) continue;
      if (/^(이|가)\s*(끝난|종료)/.test(afterLabel)) continue;
      if (/^변경/.test(afterLabel)) continue;
      const parsed = periodAfterLabel(body, idx, label);
      if (parsed.start != null) periods.push(parsed);
    }
  }
  return periods;
}

/** 단지별 신청일처럼 한 라벨 뒤에 날짜가 여러 개면 가장 이른 시작과 늦은 마감을 쓴다. */
function expandLabeledDates(
  body: string,
  idx: number,
  period: { start: IsoDate | null; end: IsoDate | null },
): { start: IsoDate | null; end: IsoDate | null } {
  const slice = body.slice(idx, idx + 420);
  const stop = /서류심사|자격심사|서류제출|서류접수기간|당첨|합격자발표|대상자발표|입주가능일/.exec(slice);
  const window = stop ? slice.slice(0, stop.index) : slice;
  let start = period.start;
  let end = period.end;
  const seen = new Set<string>();
  for (const match of window.matchAll(new RegExp(FULL_DATE.source, "g"))) {
    if (match.index === undefined || dateIsSince(window, match.index + match[0].length)) continue;
    const date = parseIsoDate(match[0]);
    if (date) seen.add(date);
  }
  for (const match of window.matchAll(new RegExp(SHORT_YEAR_DATE.source, "g"))) {
    if (match.index === undefined || dateIsSince(window, match.index + match[0].length)) continue;
    const date = parseIsoDate(`20${match[1]}-${match[2]}-${match[3]}`);
    if (date) seen.add(date);
  }
  for (const date of seen) {
    if (start == null || date < start) start = date;
    if (end == null || date > end) end = date;
  }
  return orderDateRange(start, end);
}

/** 여러 접수 기간을 하나의 창으로 합친다. 열린 마감이 있으면 마감을 비운다. */
export function unionApplicationPeriods(
  periods: Array<{ start: IsoDate | null; end: IsoDate | null }>,
): { start: IsoDate | null; end: IsoDate | null } {
  let start: IsoDate | null = null;
  let end: IsoDate | null = null;
  let openEnded = false;
  let any = false;
  for (const period of periods) {
    if (period.start == null && period.end == null) continue;
    any = true;
    if (period.start != null && (start == null || period.start < start)) start = period.start;
    if (period.start != null && period.end == null) openEnded = true;
    if (period.end != null && (end == null || period.end > end)) end = period.end;
  }
  if (!any) return { start: null, end: null };
  if (openEnded) return { start, end: null };
  return orderDateRange(start, end);
}

/** 메뉴·일정 라벨은 구체 접수기간이 없을 때만 쓴다. */
function isSchedulePeriodLabel(label: string): boolean {
  return label.includes("일정") || label.includes("청약");
}

/** 본문에서 "접수기간 : 2026. 10. 26.(월) ~ 2026.11. 06.(금)" 같은 접수 기간을 추출한다. 단지·회차가 여러 개면 가장 이른 시작과 가장 늦은 마감을 쓴다. */
export function extractApplicationPeriod(text: string): { start: IsoDate | null; end: IsoDate | null } {
  const body = compactText(decodeHtml(text));
  const application = collectLabeledPeriods(
    body,
    PERIOD_LABELS.filter((label) => label !== "서류접수" && !isSchedulePeriodLabel(label)),
  );
  if (application.length > 0) return unionApplicationPeriods(application);
  const skipDocumentFallback = hasPrimaryApplicationPeriodLabel(body);
  for (const label of PERIOD_LABELS) {
    if (skipDocumentFallback && label === "서류접수") continue;
    let from = 0;
    while (true) {
      const idx = findPeriodLabel(body, label, from);
      if (idx < 0) break;
      from = idx + label.length;
      const afterLabel = body.slice(from, from + 8).trimStart();
      if (afterLabel.includes("결과")) continue;
      if (/^(이|가)\s*(끝난|종료)/.test(afterLabel)) continue;
      if (/^변경/.test(afterLabel)) continue;
      const parsed = periodAfterLabel(body, idx, label);
      if (parsed.start != null) return parsed;
    }
  }
  return { start: null, end: null };
}

/** 본문에서 공고일 추출 */
export function extractAnnouncementDate(text: string): IsoDate | null {
  const m = compactText(text).match(/(?:모집\s*공고일|공고일)\s*[:：]?\s*(\d{4}\s*[.\-/년]\s*\d{1,2}\s*[.\-/월]\s*\d{1,2})/);
  return m ? parseIsoDate(m[1]) : null;
}

const WINNER_LABEL = /당첨자\s*발표(?:일(?:자)?)?/g;
const WINNER_DATE = /(\d{4}\s*[.\-/년]\s*\d{1,2}\s*[.\-/월]\s*\d{1,2})/;

/** 본문에서 당첨자 발표일을 추출한다. 날짜가 없거나 9999 이면 null. */
export function extractWinnerAnnouncementDate(text: string): IsoDate | null {
  const body = compactText(text);
  for (const match of body.matchAll(WINNER_LABEL)) {
    const start = (match.index ?? 0) + match[0].length;
    const window = body.slice(start, start + 48);
    const dateMatch = WINNER_DATE.exec(window);
    if (!dateMatch || dateMatch.index === undefined || dateMatch.index > 16) continue;
    const iso = parseIsoDate(dateMatch[1]);
    if (!iso || iso >= "2099-01-01") continue;
    return iso;
  }
  return null;
}

/** 공급 세대수 추출 */
export function extractHouseholds(text: string): number | null {
  const body = compactText(text);
  const patterns = [
    /공급\s*호수\s*[:：]?\s*(?:총\s*)?(?:재공급\s*)?(?:\d[\d,]*\s*개소\s*)?(\d[\d,]*)\s*(?:세대|호)/,
    /(?:공급|총)\s*(?:세대수|규모|물량)\s*[:：]?\s*(\d[\d,]*)\s*(?:세대|호)/,
    /모집\s*호수\s*[:：]?\s*(?:총\s*)?(\d[\d,]*)\s*(?:세대|호)?/,
    /모집\s*호수.{0,220}?(\d{1,4})\s*호\s*[※*]/,
    /(\d[\d,]*)\s*세대\s*(?:모집|공급)/,
    /(\d[\d,]*)\s*호\s*모집/,
    /총\s*(\d[\d,]*)\s*세대/,
  ];
  for (const pattern of patterns) {
    const match = pattern.exec(body);
    if (!match?.[1]) continue;
    const n = Number(match[1].replace(/,/g, ""));
    if (Number.isFinite(n) && n > 0) return n;
  }
  return null;
}

const ELIGIBILITY_LABEL = /(?:신청\s*자격|입주자?\s*자격(?:\s*요건)?|입주\s*대상(?:자)?\s*자격(?:\s*요건)?|신청\s*대상)/;

/** "신청자격 : ..." 등 공고 발췌 (최대 maxLength 자) */
export function extractEligibilityExcerpt(text: string, maxLength = 300): string | null {
  const body = stripBoardChrome(text);
  const pattern = new RegExp(ELIGIBILITY_LABEL.source, "g");
  for (const match of body.matchAll(pattern)) {
    const start = match.index ?? 0;
    const label = match[0]!;
    const after = body.slice(start + label.length);
    if (label.replace(/\s+/g, "") === "입주자격" && /^[가-힣]/.test(after)) continue;
    const rest = after.replace(/^\s*[:：]?\s*/, "");
    if (rest.length < 10) continue;
    const captured = body.slice(start);
    const excerpt = captured.slice(0, maxLength);
    return excerpt.length < captured.length ? `${excerpt}…` : excerpt;
  }
  return null;
}

const EXCLUDE_TITLE =
  /(당첨자|당첨선|당첨결과|추첨결과|선정결과|합격자|결과\s*(?:발표|안내)?|발표|경쟁률|계약\s*체결|계약안내|서류\s*(?:제출|심사)|심사대상|재계약|입주\s*(?:안내|예정)|동호수|접수\s*마감\s*안내|설명회|점검|견학|개최|질의|공급\s*일정\s*변경|일정\s*변경|분양\s*가격|가격\s*공개|출시|중지)/;
const EXCLUDE_NON_HOUSING = /(상가|토지(?!임대부)|점포|근린생활|주차장|공장|용지|산업시설|지식산업|창고|현상설계|입찰|공사\s*계약)/;
const INCLUDE_TITLE = /(모집|공급|분양|청약|신청\s*접수|매각)/;

/** 게시판 글 중 '입주자 모집/분양/청약' 공고만 남긴다. */
export function isRecruitmentTitle(title: string): boolean {
  const t = compactText(title);
  if (EXCLUDE_NON_HOUSING.test(t)) return false;
  if (EXCLUDE_TITLE.test(t)) return false;
  if (/안내/.test(t) && !/공고/.test(t)) return false;
  return INCLUDE_TITLE.test(t);
}

/** 서울 시군구 목록(제목 파싱용) */
export const SEOUL_GU = [
  "강남구", "강동구", "강북구", "강서구", "관악구", "광진구", "구로구", "금천구", "노원구", "도봉구", "동대문구", "동작구", "마포구",
  "서대문구", "서초구", "성동구", "성북구", "송파구", "양천구", "영등포구", "용산구", "은평구", "종로구", "중구", "중랑구",
];

/** 인천 시군구 목록 */
export const INCHEON_SIGUNGU = ["중구", "동구", "미추홀구", "연수구", "남동구", "부평구", "계양구", "서구", "강화군", "옹진군"];

/** 제목에서 시군구 이름을 찾는다. 긴 이름 우선(예: '동대문구' 가 '동구' 보다 먼저). */
export function guessSigungu(title: string, candidates: string[]): string | null {
  const sorted = [...candidates].sort((a, b) => b.length - a.length);
  return sorted.find((c) => title.includes(c)) ?? null;
}
