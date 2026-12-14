import { withOrderedDates } from "@/common/domain/date";
import type { BenefitProgram, BenefitProgramDraft, ProgramSourceRef } from "./program";
import { uniqueRegions } from "@/common/domain/region";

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

/** 기관명 정규화 */
export function normalizeOrganization(org: string): string {
  return org.replace(/\s+/g, "").toLowerCase();
}

/** 제목 정규화(병합키용) */
export function normalizeTitle(title: string): string {
  return title
    .replace(/[\[(（【]\s*(정정|변경|재공고|연장|수정)[^\])）】]*[\])）】]/g, "")
    .replace(/[^0-9A-Za-z가-힣]/g, "")
    .toLowerCase();
}

/** 동일 정책 판별 병합키 */
export function buildMergeKey(draft: Pick<BenefitProgramDraft, "title" | "organization" | "applicationEnd">): string {
  return [normalizeTitle(draft.title), normalizeOrganization(draft.organization), draft.applicationEnd ?? ""].join("|");
}

/** 병합키로부터 안정적인 정책 ID */
export function buildProgramId(mergeKey: string): string {
  return `b_${cyrb53(mergeKey).toString(36)}`;
}

/** 초안에 id·mergeKey 부여 */
export function createProgram(draft: BenefitProgramDraft): BenefitProgram {
  const mergeKey = buildMergeKey(draft);
  return { ...withOrderedDates(draft), mergeKey, id: buildProgramId(mergeKey) };
}

/** 같은 정책: 병합키 같거나 동일 소스·외부 ID 공유 */
export function isSameProgram(a: BenefitProgram, b: BenefitProgram): boolean {
  if (a.mergeKey === b.mergeKey) return true;
  return a.sources.some((sa) => b.sources.some((sb) => sa.source === sb.source && sa.externalId === sb.externalId));
}

/** 두 출처 목록을 합친다. */
function unionSources(existing: ProgramSourceRef[], incoming: ProgramSourceRef[]): ProgramSourceRef[] {
  const map = new Map<string, ProgramSourceRef>();
  for (const s of existing) map.set(`${s.source}:${s.externalId}`, s);
  for (const s of incoming) map.set(`${s.source}:${s.externalId}`, s);
  return [...map.values()];
}

/** 기존 정책에 신규 수집분 병합. id 는 기존 유지 */
/** 같은 정책을 하나로 합친다. */
export function mergeProgram(existing: BenefitProgram, incoming: BenefitProgram): BenefitProgram {
  const tags = [...new Set([...existing.tags, ...incoming.tags])];
  return withOrderedDates({
    id: existing.id,
    mergeKey: incoming.mergeKey,
    title: existing.title,
    organization: existing.organization,
    categoryId: existing.categoryId !== "other" ? existing.categoryId : incoming.categoryId,
    tags,
    regions: uniqueRegions([...existing.regions, ...incoming.regions]),
    applicationStart: incoming.applicationStart ?? existing.applicationStart,
    applicationEnd: incoming.applicationEnd ?? existing.applicationEnd,
    announcementDate: incoming.announcementDate ?? existing.announcementDate,
    summary: incoming.summary ?? existing.summary,
    url: existing.url ?? incoming.url,
    sources: unionSources(existing.sources, incoming.sources),
  });
}
