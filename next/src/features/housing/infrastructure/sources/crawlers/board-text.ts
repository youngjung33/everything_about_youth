import { orderDateRange, parseIsoDate, type IsoDate } from "@/common/domain/date";
import { stripBoardChrome } from "@/features/housing/domain/catalog-text";

const FULL_DATE = /(\d{4})\s*[.\-/년]\s*(\d{1,2})\s*[.\-/월]\s*(\d{1,2})/;
const SHORT_YEAR_DATE = /(?<!\d)(\d{2})\s*[.\-/년]\s*(\d{1,2})\s*[.\-/월]\s*(\d{1,2})/;
const PARTIAL_DATE = /(\d{1,2})\s*[.월/]\s*(\d{1,2})/;
const DAY_ONLY = /(\d{1,2})\s*일/;

const PERIOD_LABELS = [
  "온라인접수기간",
  "접수처운영기간",
  "접수기간",
  "신청기간",
  "청약접수",
  "신청접수",
  "접수일정",
  "모집기간",
  "접수일",
  "청약신청일정",
  "인터넷 청약",
  "인터넷청약",
  "신청일정",
  "모집일정",
  "서류접수",
];

/** "…기간" 라벨. 어디를 띄어 써도 같은 라벨로 읽는다. */
const PERIOD_WORDS = ["온라인접수기간", "접수처운영기간", "서류접수기간", "접수기간", "신청기간", "모집기간"];
/** 낱말 사이만 띄어 쓴 라벨. "접수일 정정"을 접수일정으로 읽지 않도록 낱말 안은 붙어 있어야 한다. */
const SPLIT_WORDS = [["청약신청", "일정"], ["접수", "일정"], ["신청", "일정"], ["모집", "일정"], ["서류", "접수"]];
/** 글자마다 띄어 썼을 때만 붙이는 라벨과 중단어. 긴 것부터 적는다. */
const SPACED_WORDS = [
  "서류제출대상자", "청약신청일정", "당첨자발표", "합격자발표", "대상자발표", "입주가능일", "인터넷청약",
  "접수일정", "신청일정", "모집일정", "서류접수", "서류제출", "서류심사", "자격심사", "청약접수", "신청접수", "접수일",
];
const LABEL_SPACING: Array<[RegExp, string]> = [
  ...PERIOD_WORDS.map((word): [RegExp, string] => [new RegExp([...word].join("\\s*"), "g"), word]),
  ...SPACED_WORDS.map((word): [RegExp, string] => [new RegExp([...word].join("\\s+"), "g"), word]),
  ...SPLIT_WORDS.map((parts): [RegExp, string] => [new RegExp(parts.join("\\s+"), "g"), parts.join("")]),
];

/** "접 수 기 간"처럼 띄어 쓴 라벨을 붙여 띄어쓰기와 상관없이 찾게 한다. */
function joinSpacedLabels(body: string): string {
  return LABEL_SPACING.reduce((text, [pattern, word]) => text.replace(pattern, word), body);
}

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

const WEEKDAYS = "일월화수목금토";
const WEEKDAY_AFTER_DATE = /^\s*[.일]?\s*[(（\[]?\s*([일월화수목금토])\s*(?:요일)?\s*[)）\]]/;

/**
 * 마감이 시작보다 앞서고, 적힌 요일이 시작 연도(또는 다음 해)의 같은 월·일과 맞으며 시작일 이후이면
 * 연도 오기로 보고 고친다. 아니면 원래 마감일을 돌려준다.
 */
export function correctEndYear(start: IsoDate, end: IsoDate, afterEnd: string): IsoDate {
  if (end >= start) return end;
  const weekday = WEEKDAY_AFTER_DATE.exec(afterEnd)?.[1];
  if (!weekday) return end;
  const startYear = Number(start.slice(0, 4));
  for (const year of [startYear, startYear + 1]) {
    const candidate = parseIsoDate(`${year}${end.slice(4)}`);
    if (!candidate || candidate < start) continue;
    if (WEEKDAYS[new Date(`${candidate}T00:00:00Z`).getUTCDay()] === weekday) return candidate;
  }
  return end;
}

/** 연도 오기 때문에 시작·마감이 뒤바뀌어 저장된 기간을 원문으로 바로잡는다. 해당하지 않으면 null. */
export function repairSwappedPeriod(start: IsoDate | null, end: IsoDate | null, excerpt: string): { start: IsoDate; end: IsoDate } | null {
  if (!start || !end || !excerpt) return null;
  const fixed = extractApplicationPeriod(excerpt);
  if (fixed.start !== end || !fixed.end || fixed.end.slice(4) !== start.slice(4) || fixed.end === start) return null;
  return { start: fixed.start, end: fixed.end };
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

/** 신청 기간 창에서 서류·발표·전시관 예약 일정은 잘라 낸다. 서류접수 라벨 자체는 그대로 둔다. */
function clipBeforeDocumentSchedule(segment: string, label: string): string {
  if (label === "서류접수" || label.includes("서류접수")) return segment;
  const stop =
    /서류제출대상자|서류제출|서류\s*제출|서류접수|당첨자?\s*발표|합격자발표|예약신청기간|주택전시관|관람기간/.exec(
      segment,
    );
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
  let typoEnd: IsoDate | null = null; // 연도를 고치기 전의 마감일
  if (sep >= 0) {
    end = null;
    const afterSep = rest.slice(sep + 1, sep + 81);
    const fixEnd = (parsed: IsoDate | null, match: RegExpExecArray) => {
      if (!parsed) return parsed;
      const fixed = correctEndYear(start, parsed, afterSep.slice(match.index + match[0].length));
      if (fixed !== parsed) typoEnd = parsed;
      return fixed;
    };
    const full = FULL_DATE.exec(afterSep);
    if (full && full.index !== undefined && full.index < 20 && !dateIsSince(afterSep, full.index + full[0].length)) {
      end = fixEnd(parseIsoDate(full[0]), full);
    } else {
      const short = SHORT_YEAR_DATE.exec(afterSep);
      if (short && short.index !== undefined && short.index < 20 && !dateIsSince(afterSep, short.index + short[0].length)) {
        end = fixEnd(parseIsoDate(`20${short[1]}-${short[2]}-${short[3]}`), short);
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
  return expandLabeledDates(body, idx, withSchedule, typoEnd);
}

/** 라벨이 더 긴 단어의 일부이거나 청약 접수가 아닌 안내이면 건너뛴다. */
function isIgnoredPeriodLabel(body: string, label: string, idx: number): boolean {
  const before = body.slice(Math.max(0, idx - 3), idx);
  const after = body.slice(idx + label.length, idx + label.length + 12).trimStart();
  if ((label === "접수기간" || label === "접수일") && /(?:서류|등기) ?$/.test(before)) return true;
  // 예약신청기간 안의 신청기간은 전시관 예약이지 청약 접수가 아니다.
  if (label === "신청기간" && /예약\s*$/.test(before)) return true;
  if ((label === "청약접수" || label === "신청접수") && /^(불가|만\s*가능)/.test(after)) return true;
  if ((label === "인터넷 청약" || label === "인터넷청약") && /^접수/.test(after)) return true;
  return false;
}

/** 라벨이 더 긴 단어의 일부이면 건너뛴다. 예: 서류접수기간 안의 접수기간, 무주택 판정에 쓰는 등기접수일. */
function findPeriodLabel(body: string, label: string, from: number): number {
  let idx = from;
  while (true) {
    idx = body.indexOf(label, idx);
    if (idx < 0) return -1;
    if (isIgnoredPeriodLabel(body, label, idx)) {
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
  ignored: IsoDate | null = null,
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
    if (date === ignored) continue;
    if (start == null || date < start) start = date;
    if (end == null || date > end) end = date;
  }
  // "9.1 ~ 소진 시까지"는 시작일을 다시 읽은 것뿐이므로 마감이 아니다.
  if (period.end == null && end === start) end = null;
  return orderDateRange(start, end);
}

/** 같은 날 시작하는 기간에 마감일이 따로 적혀 있으면 true. 시작일만 읽힌 하루짜리는 마감이 적힌 것으로 보지 않는다. */
function hasDatedEnd(periods: Array<{ start: IsoDate | null; end: IsoDate | null }>, start: IsoDate): boolean {
  return periods.some((p) => p.start === start && p.end != null && p.end > start);
}

/** 여러 접수 기간을 하나의 창으로 합친다. 열린 마감이 있으면 마감을 비우되, 시작일이 같은 기간에 마감이 적혀 있으면 같은 회차로 보고 그 마감을 쓴다. */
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
    if (period.start != null && period.end == null && !hasDatedEnd(periods, period.start)) openEnded = true;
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
  const body = joinSpacedLabels(compactText(decodeHtml(text)));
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

/** 마이홈 상세에서 접수 기간을 읽는다. 공고일~당첨발표 일정은 실제 접수가 아니면 버린다. */
export function parseMyhomeApplicationPeriod(html: string): { start: IsoDate | null; end: IsoDate | null } {
  const text = htmlToPlain(html);
  const labeled = extractApplicationPeriod(text);
  if (labeled.start != null && !isMyhomePlaceholderPeriod(text, labeled)) return labeled;
  const guidance = myhomeGuidanceApplicationPeriod(text);
  if (guidance.start != null) return guidance;
  const scheduled = extractApplicationPeriod(
    text.replaceAll("일반공급 일정", "접수일정").replaceAll("특별공급 일정", "접수일정").replaceAll("우선공급 일정", "접수일정"),
  );
  if (scheduled.start != null && !isMyhomePlaceholderPeriod(text, scheduled)) return scheduled;
  return { start: null, end: null };
}

/** 일정 안내의 `신청 :` 기간. 주택열람 기간은 쓰지 않는다. */
function myhomeGuidanceApplicationPeriod(text: string): { start: IsoDate | null; end: IsoDate | null } {
  const idx = text.indexOf("일정관련 안내사항");
  if (idx < 0) return { start: null, end: null };
  let slice = text.slice(idx);
  const stop = slice.indexOf("제목 내용");
  if (stop > 0) slice = slice.slice(0, stop);
  return extractApplicationPeriod(slice.replace(/신청\s*[:：]/g, "신청기간 :"));
}

/** 마이홈 공급 일정이 모집공고일부터 당첨자 발표일까지이면 실제 접수 창이 아니다. */
function isMyhomePlaceholderPeriod(text: string, period: { start: IsoDate | null; end: IsoDate | null }): boolean {
  if (period.start == null || period.end == null) return false;
  if (/수시/.test(text)) return false;
  return extractAnnouncementDate(text) === period.start && extractWinnerAnnouncementDate(text) === period.end;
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
const EXCLUDE_ALWAYS = /(현상설계|입찰|공사\s*계약|(?:단지|아파트|주택)\s*내\s*(?:상가|점포|근린생활|주차장))/;
const NON_HOUSING_WORD = /상가|토지(?!임대부)|점포|근린생활|주차장|공장|용지|산업시설|지식산업|창고/g;
const HOUSING_NOUN = /주택(?!\s*(?:용지|건설))|아파트|오피스텔|기숙사|하우스|빌라|원룸/;
/** 무엇을 모집·거래하는지 가르는 말. "임대주택"처럼 주택을 꾸미면 해당하지 않는다. */
const DEAL_WORD = /(?:입점|입주|임차|분양|공급|매각|임대(?!부)|모집)(?!\s*(?:주택|아파트|오피스텔))/;
const SHOP_WORD = /상가|점포|근린생활/;
const INCLUDE_TITLE = /(모집|공급|분양|청약|신청\s*접수|매각|예비\s*입주자|입주자격\s*완화|자격\s*완화)/;

/**
 * 모집 대상이 상가·토지 같은 비주택이면 true.
 * 비주택 단어 뒤에 주택이 먼저 나오면("토지지원 사회주택") 꾸미는 말로 보고, 거래하는 말이 먼저면("토지 매각") 대상으로 본다.
 */
function targetsNonHousing(title: string): boolean {
  if (EXCLUDE_ALWAYS.test(title)) return true;
  return [...title.matchAll(NON_HOUSING_WORD)].some((match) => {
    const rest = title.slice(match.index + match[0].length);
    const housing = HOUSING_NOUN.exec(rest);
    if (!housing) return true;
    if (/[(（[]/.test(rest.slice(0, housing.index))) return true;
    const deal = DEAL_WORD.exec(rest);
    return deal !== null && deal.index < housing.index;
  });
}

/** 제목 규칙이 버렸지만 주택 모집공고로 보이면 true. 규칙이 놓친 글을 로그로 드러낼 때 쓴다. */
export function looksLikeDroppedRecruitment(title: string): boolean {
  const t = compactText(title);
  if (isRecruitmentTitle(t) || EXCLUDE_TITLE.test(t) || SHOP_WORD.test(t)) return false;
  return HOUSING_NOUN.test(t) && t.includes("모집");
}

/** 게시판 글 중 입주자 모집·분양·청약·예비입주자·자격완화 공고만 남긴다. */
export function isRecruitmentTitle(title: string): boolean {
  const t = compactText(title);
  if (targetsNonHousing(t)) return false;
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
