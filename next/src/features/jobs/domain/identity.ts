import { withOrderedDates } from "@/common/domain/date";
import type { JobPosting, JobPostingDraft, JobPostingSourceRef } from "./job-posting";
import { uniqueRegions } from "@/common/domain/region";

/** 문자열 해시. 안내·공고 id 에 쓴다. */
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

/** 기관명을 병합키용으로 정규화한다. */
export function normalizeOrganization(org: string): string {
  return org.replace(/\s+/g, "").toLowerCase();
}

/** 제목에서 괄호 정정 표기 등을 제거하고 비교용 문자열을 만든다. */
export function normalizeTitle(title: string): string {
  return title
    .replace(/[\[(（【]\s*(정정|변경|재공고|연장|수정)[^\])）】]*[\])）】]/g, "")
    .replace(/[^0-9A-Za-z가-힣]/g, "")
    .toLowerCase();
}

/** 동일 채용 공고 판별용 병합키 */
export function buildMergeKey(draft: Pick<JobPostingDraft, "sources"> & { mergeKeyHint?: string }): string {
  const primary = draft.sources[0];
  if (primary) return `${primary.source}:${primary.externalId}`;
  return draft.mergeKeyHint ?? "unknown";
}

/** 채용 공고 id 를 만든다. */
export function buildJobPostingId(mergeKey: string): string {
  return `j_${cyrb53(mergeKey).toString(36)}`;
}

/** 초안에서 채용 공고를 만든다. */
export function createJobPosting(draft: JobPostingDraft): JobPosting {
  const mergeKey = buildMergeKey(draft);
  return { ...withOrderedDates(draft), mergeKey, id: buildJobPostingId(mergeKey) };
}

/** 같은 채용 공고인지. */
export function isSameJobPosting(a: JobPosting, b: JobPosting): boolean {
  if (a.mergeKey === b.mergeKey) return true;
  return a.sources.some((sa) => b.sources.some((sb) => sa.source === sb.source && sa.externalId === sb.externalId));
}

/** 두 출처 목록을 합친다. */
function unionSources(existing: JobPostingSourceRef[], incoming: JobPostingSourceRef[]): JobPostingSourceRef[] {
  const map = new Map<string, JobPostingSourceRef>();
  for (const s of existing) map.set(`${s.source}:${s.externalId}`, s);
  for (const s of incoming) map.set(`${s.source}:${s.externalId}`, s);
  return [...map.values()];
}

/** 같은 채용 공고를 하나로 합친다. */
export function mergeJobPosting(existing: JobPosting, incoming: JobPosting): JobPosting {
  const tags = [...new Set([...existing.tags, ...incoming.tags])];
  return withOrderedDates({
    id: existing.id,
    mergeKey: incoming.mergeKey,
    title: incoming.title,
    organization: incoming.organization,
    // curated 는 직접 고른 유형이므로 other 로 바꾼 것도 반영한다.
    hireTypeId:
      incoming.hireTypeId !== "other" || incoming.mergeKey.startsWith("curated:") ? incoming.hireTypeId : existing.hireTypeId,
    tags,
    regions: uniqueRegions([...existing.regions, ...incoming.regions]),
    applicationStart: incoming.applicationStart ?? existing.applicationStart,
    applicationEnd: incoming.applicationEnd ?? existing.applicationEnd,
    announcementDate: incoming.announcementDate ?? existing.announcementDate,
    summary: incoming.summary ?? existing.summary,
    url: incoming.url ?? existing.url,
    careerLevel: incoming.careerLevel ?? existing.careerLevel,
    educationLevel: incoming.educationLevel ?? existing.educationLevel,
    payLabel: incoming.payLabel ?? existing.payLabel,
    sources: unionSources(existing.sources, incoming.sources),
  });
}
