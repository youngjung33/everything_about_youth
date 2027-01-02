import { parseIsoDate, withOrderedDates, type IsoDate } from "@/common/domain/date";
import { uniqueRegions } from "@/common/domain/region";
import { normalizeAnnouncementDate, normalizeEligibilityText } from "@/features/housing/domain/catalog-text";
import { normalizeCatalogClassification } from "./catalog-repair";
import type { HousingType, SupplyType } from "./enums";
import type { Complex, Notice, NoticeDraft, NoticeSourceRef } from "./notice";

/** 접수 기간·공고일·발췌를 저장용으로 정규화한다. 병합키는 호출 전 원본으로 만든다. */
function withNormalizedCatalogFields(notice: Notice): Notice {
  const ordered = normalizeCatalogClassification(withOrderedDates(notice));
  const title = ordered.title.replace(/\s+new$/i, "").trim();
  return {
    ...ordered,
    title,
    announcementDate: normalizeAnnouncementDate(
      ordered.announcementDate,
      ordered.applicationStart,
      ordered.applicationEnd,
      title,
    ),
    eligibilityText: normalizeEligibilityText(
      ordered.eligibilityText,
      ordered.applicationStart,
      ordered.applicationEnd,
      title,
    ),
  };
}

/** 53bit 비암호화 해시 (cyrb53). 결정적 ID 생성용. */
function cyrb53(str: string, seed = 0): number {
  let h1 = 0xdeadbeef ^ seed;
  let h2 = 0x41c6ce57 ^ seed;
  for (let i = 0; i < str.length; i++) {
    const ch = str.charCodeAt(i);
    h1 = Math.imul(h1 ^ ch, 2654435761);
    h2 = Math.imul(h2 ^ ch, 1597334677);
  }
  h1 = Math.imul(h1 ^ (h1 >>> 16), 2246822507) ^ Math.imul(h2 ^ (h2 >>> 13), 3266489909);
  h2 = Math.imul(h2 ^ (h2 >>> 16), 2246822507) ^ Math.imul(h1 ^ (h1 >>> 13), 3266489909);
  return 4294967296 * (2097151 & h2) + (h1 >>> 0);
}

const ORG_ALIASES: Array<[RegExp, string]> = [
  [/한국토지주택공사|^lh(공사)?$/i, "lh"],
  [/서울주택도시(개발)?공사|^sh(공사)?$/i, "sh"],
  [/경기주택도시공사|^gh(공사)?$/i, "gh"],
  [/인천도시공사|^ih(공사)?$/i, "ih"],
];

/** 기관명을 병합키용으로 정규화한다. */
export function normalizeOrganization(org: string): string {
  const compact = org.replace(/\s+/g, "");
  for (const [pattern, name] of ORG_ALIASES) {
    if (pattern.test(compact)) return name;
  }
  return compact.toLowerCase();
}

/** 제목에서 괄호 정정 표기 등을 제거하고 비교용 문자열을 만든다. */
export function normalizeTitle(title: string): string {
  return title
    .replace(/[\[(（【]\s*(정정|변경|재공고|연장|수정)[^\])）】]*[\])）】]/g, "")
    .replace(/[^0-9A-Za-z가-힣]/g, "")
    .toLowerCase();
}

/** 동일 공고 판별용 병합키 */
export function buildMergeKey(draft: Pick<NoticeDraft, "title" | "organization" | "applicationEnd">): string {
  return [normalizeTitle(draft.title), normalizeOrganization(draft.organization), draft.applicationEnd ?? ""].join("|");
}

/** 병합키로부터 안정적인 공고 ID */
export function buildNoticeId(mergeKey: string): string {
  return `n_${cyrb53(mergeKey).toString(36)}`;
}

/** 초안에 id·mergeKey 를 부여해 Notice 를 만든다. */
export function createNotice(draft: NoticeDraft): Notice {
  const mergeKey = buildMergeKey(draft);
  return withNormalizedCatalogFields({
    ...draft,
    receptionClosed: Boolean(draft.receptionClosed),
    mergeKey,
    id: buildNoticeId(mergeKey),
  });
}

/** 제목에서 단지·블록 식별자를 뽑는다. 블록 표기가 없으면 null. */
export function housingBlockKey(title: string): string | null {
  const compact = normalizeTitle(title)
    .replace(/지구/g, "")
    .replace(/본청약/g, "")
    .replace(/입주자모집공고/g, "")
    .replace(/입주자모집/g, "");
  const m = compact.match(/(.+?)([a-z]?\d+)(?:블록|bl)/);
  if (!m?.[1] || !m[2] || m[1].length < 2) return null;
  return `${m[1]}|${m[2]}`;
}

/** 공고 출처에 해당 소스가 있으면 true. */
function hasSource(notice: Notice, source: NoticeSourceRef["source"]): boolean {
  return notice.sources.some((item) => item.source === source);
}

/** LH 공고와 청약홈 공고의 짝이면 true. 청약홈 기관명이 시공사여도 된다. */
function isLhApplyhomePair(a: Notice, b: Notice): boolean {
  const lh = (notice: Notice) => hasSource(notice, "lh") || normalizeOrganization(notice.organization) === "lh";
  const applyhome = (notice: Notice) => hasSource(notice, "applyhome");
  return (lh(a) && applyhome(b)) || (lh(b) && applyhome(a));
}

/** 같은 블록이라도 공급 상품이 다르면 구분한다. LH 는 제목에 없어도 분류 코드 55 가 지분적립형이다. */
function housingProductKey(notice: Notice): string {
  const compact = normalizeTitle(notice.title);
  const lhShare = notice.sources.some((source) => {
    if (source.source !== "lh" || !source.raw || typeof source.raw !== "object") return false;
    const raw = source.raw as { UPP_AIS_TP_CD?: unknown; UPP_AIS_TP_NM?: unknown; AIS_TP_CD_NM?: unknown };
    return String(raw.UPP_AIS_TP_CD ?? "") === "55" || /지분적립/.test(`${raw.UPP_AIS_TP_NM ?? ""}${raw.AIS_TP_CD_NM ?? ""}`);
  });
  return [compact.includes("지분적립") || lhShare ? "share" : "", compact.includes("오피스텔") ? "officetel" : "", compact.includes("기존임차인") ? "tenant" : ""].join(
    "|",
  );
}

/** 매입임대와 청년매입임대는 같은 공급의 분류 차이일 수 있어 호환으로 본다. */
function compatibleSupplyTypes(a: SupplyType, b: SupplyType): boolean {
  if (a === "other" || b === "other" || a === b) return true;
  const purchase = (type: SupplyType) => type === "purchase_rental" || type === "youth_purchase_rental";
  return purchase(a) && purchase(b);
}

/** 같은 마감·블록이면 LH 목록과 청약홈 제목·기관이 달라도 같은 공급으로 본다. */
function isSameHousingBlockNotice(a: Notice, b: Notice): boolean {
  if (!a.applicationEnd || a.applicationEnd !== b.applicationEnd) return false;
  if (normalizeOrganization(a.organization) !== normalizeOrganization(b.organization) && !isLhApplyhomePair(a, b)) return false;
  if (!compatibleSupplyTypes(a.supplyType, b.supplyType)) return false;
  if (housingProductKey(a) !== housingProductKey(b)) return false;
  const left = housingBlockKey(a.title);
  const right = housingBlockKey(b.title);
  return left !== null && left === right;
}

/** 같은 기관·제목·공고일이면 정정으로 마감일이 달라져도 같은 모집으로 본다. */
function isSameAnnouncementRound(a: Notice, b: Notice): boolean {
  if (!a.announcementDate || a.announcementDate !== b.announcementDate) return false;
  if (normalizeOrganization(a.organization) !== normalizeOrganization(b.organization)) return false;
  return normalizeTitle(a.title) === normalizeTitle(b.title);
}

/** 같은 공고인지 판정: 병합키, 같은 소스 외부 ID, 같은 블록·마감, 또는 같은 제목·공고일. */
export function isSameNotice(a: Notice, b: Notice): boolean {
  if (a.mergeKey === b.mergeKey) return true;
  if (a.sources.some((sa) => b.sources.some((sb) => sa.source === sb.source && sa.externalId === sb.externalId))) return true;
  return isSameHousingBlockNotice(a, b) || isSameAnnouncementRound(a, b);
}

/** 두 출처 목록을 합친다. */
function unionSources(existing: NoticeSourceRef[], incoming: NoticeSourceRef[]): NoticeSourceRef[] {
  const map = new Map<string, NoticeSourceRef>();
  for (const s of existing) map.set(`${s.source}:${s.externalId}`, s);
  for (const s of incoming) map.set(`${s.source}:${s.externalId}`, s); // 최신 수집분으로 교체
  return [...map.values()];
}

/** 단지 세대 수 합. */
function unitCount(complexes: Complex[]): number {
  return complexes.reduce((sum, c) => sum + c.units.length, 0);
}

/** 병합할 단지 목록을 고른다. */
function pickComplexes(existing: Complex[], incoming: Complex[]): Complex[] {
  if (incoming.length === 0) return existing;
  if (existing.length === 0) return incoming;
  // 단위 정보가 더 풍부한 쪽을 채택, 같으면 최신(incoming)
  return unitCount(existing) > unitCount(incoming) ? existing : incoming;
}

/** LH·청약홈·게시판처럼 마이홈보다 접수 상태를 우선하는 출처인지 본다. */
function sourceAuthority(notice: Notice): number {
  if (notice.sources.some((source) => source.source !== "myhome" && source.source !== "demo")) return 2;
  if (notice.sources.some((source) => source.source === "myhome")) return 1;
  return 0;
}

/** 권한이 높은 출처의 날짜를 쓰고, 비어 있으면 다른 쪽으로 채운다. */
function pickMergedDate(
  existing: Notice,
  incoming: Notice,
  key: "applicationStart" | "applicationEnd",
): Notice["applicationStart"] {
  const existingRank = sourceAuthority(existing);
  const incomingRank = sourceAuthority(incoming);
  // 공식 게시판이 시작일만 있고 마감이 비어 있으면 상시 접수로 다시 연다.
  if (key === "applicationEnd" && incoming.applicationEnd == null && incoming.applicationStart != null && incomingRank >= existingRank) {
    return null;
  }
  if (incomingRank > existingRank) return incoming[key] ?? existing[key];
  if (existingRank > incomingRank) return existing[key] ?? incoming[key];
  return incoming[key] ?? existing[key];
}

/** LH 원본 공고상태를 읽는다. */
function lhPanStatus(source: NoticeSourceRef): string | null {
  if (source.source !== "lh" || !source.raw || typeof source.raw !== "object") return null;
  const status = (source.raw as { PAN_SS?: unknown }).PAN_SS;
  return typeof status === "string" && status.trim() ? status : null;
}

/** LH 원본 상태가 마감·발표이면 true. */
function isLhPanClosed(status: string): boolean {
  return /마감|발표/.test(status);
}

/** 아직 공고중·접수중인 LH 회차의 마감일. */
function lhOpenClsgDates(sources: NoticeSourceRef[]): IsoDate[] {
  const ends: IsoDate[] = [];
  for (const source of sources) {
    const status = lhPanStatus(source);
    if (!status || isLhPanClosed(status)) continue;
    const raw = source.raw as { CLSG_DT?: unknown };
    const end = parseIsoDate(typeof raw.CLSG_DT === "string" || typeof raw.CLSG_DT === "number" ? raw.CLSG_DT : null);
    if (end) ends.push(end);
  }
  return ends;
}

/** 병합된 LH 회차 중 마감·발표 상태가 하나라도 있으면 true. */
function lhAnyPanClosed(sources: NoticeSourceRef[]): boolean {
  return sources.some((source) => {
    const status = lhPanStatus(source);
    return status !== null && isLhPanClosed(status);
  });
}

/** 병합된 LH 회차 중 아직 공고중·접수중인 상태가 있으면 true. */
function lhAnyPanOpen(sources: NoticeSourceRef[]): boolean {
  return sources.some((source) => {
    const status = lhPanStatus(source);
    return status !== null && !isLhPanClosed(status);
  });
}

/** LH 발췌가 마감·발표 회차에서 온 문구이면 true. */
function isClosedLhEligibility(text: string | null): boolean {
  return Boolean(text && /공고 상태:\s*(접수마감|당첨자발표|계약마감)/.test(text));
}

/** 정정 회차가 아직 열려 있으면 이전 마감 회차 요약을 쓰지 않는다. */
function pickMergedEligibility(existing: Notice, incoming: Notice, sources: NoticeSourceRef[]): string | null {
  const incomingText = incoming.eligibilityText;
  const existingText = existing.eligibilityText;
  if (lhAnyPanOpen(sources) || lhOpenClsgDates(sources).length > 0) {
    if (incomingText && !isClosedLhEligibility(incomingText)) return incomingText;
    if (existingText && !isClosedLhEligibility(existingText)) return existingText;
  }
  return incomingText ?? existingText;
}

/** 더 늦은 날짜를 고른다. */
function laterDate(a: IsoDate | null, b: IsoDate | null): IsoDate | null {
  if (!a) return b;
  if (!b) return a;
  return a >= b ? a : b;
}

/** 공식 상태를 아는 출처이면 그 마감 여부를 쓰고, 아니면 이미 저장된 공식 마감을 지킨다. */
function pickReceptionClosed(existing: Notice, incoming: Notice): boolean {
  const incomingKnows = incoming.sources.some(
    (source) => source.source === "lh" || source.source === "sh" || source.source === "ih" || source.source === "gh",
  );
  if (incomingKnows) return Boolean(incoming.receptionClosed);
  return Boolean(existing.receptionClosed || incoming.receptionClosed);
}

/** 기존 출처를 모두 새로 수집했거나 더 권위 있는 출처이면 새 분류를 쓴다. */
function pickSupplyType(existing: Notice, incoming: Notice): SupplyType {
  if (existing.supplyType === "other") return incoming.supplyType;
  if (incoming.supplyType === "other") return existing.supplyType;
  const refreshed = existing.sources.every((old) =>
    incoming.sources.some((next) => next.source === old.source && next.externalId === old.externalId),
  );
  if ((refreshed && existing.sources.length > 0) || sourceAuthority(incoming) > sourceAuthority(existing)) return incoming.supplyType;
  if (existing.supplyType === "purchase_rental" && incoming.supplyType === "youth_purchase_rental") return incoming.supplyType;
  return existing.supplyType;
}

/** 기존 공고(existing)에 새로 수집한 공고(incoming)를 병합한다. id는 기존 것을 유지한다. */
export function mergeNotice(existing: Notice, incoming: Notice): Notice {
  const housingTypes = [...new Set<HousingType>([...existing.housingTypes, ...incoming.housingTypes])];
  const sources = unionSources(existing.sources, incoming.sources);
  let applicationEnd = pickMergedDate(existing, incoming, "applicationEnd");
  const openEnds = lhOpenClsgDates(sources);
  if (openEnds.length > 0) {
    applicationEnd = laterDate(applicationEnd, openEnds.sort().at(-1) ?? null);
  } else if (lhAnyPanClosed(sources)) {
    const ends = [existing.applicationEnd, incoming.applicationEnd].filter((date): date is string => Boolean(date)).sort();
    applicationEnd = ends[0] ?? applicationEnd;
  }
  return withNormalizedCatalogFields({
    id: existing.id,
    mergeKey: incoming.mergeKey,
    title: existing.title,
    organization: existing.organization,
    supplyType: pickSupplyType(existing, incoming),
    housingTypes,
    regions: uniqueRegions([...existing.regions, ...incoming.regions]),
    applicationStart: pickMergedDate(existing, incoming, "applicationStart"),
    applicationEnd,
    receptionClosed: pickReceptionClosed(existing, incoming),
    announcementDate: incoming.announcementDate ?? existing.announcementDate,
    winnerAnnouncementDate: incoming.winnerAnnouncementDate ?? existing.winnerAnnouncementDate,
    totalHouseholds: incoming.totalHouseholds ?? existing.totalHouseholds,
    eligibilityText: pickMergedEligibility(existing, incoming, sources),
    url: existing.url ?? incoming.url,
    complexes: pickComplexes(existing.complexes, incoming.complexes),
    sources,
  });
}
