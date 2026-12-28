import type { NoticeSourceRef } from "./notice";

/** 공공 API 원본에서 접수기간을 정하는 필드 */
const DATE_FIELDS = ["CLSG_DT", "beginDe", "endDe", "rcritBeginDe", "rcritEndDe"] as const;

/**
 * 출처 원본이 말하는 접수기간을 비교용 문자열로 만든다.
 * 지난 수집과 같으면 API 는 새 정보를 주지 않은 것이므로, 공식 원문으로 고친 날짜를 되돌릴 이유가 없다.
 */
export function sourceDateSignature(source: NoticeSourceRef): string {
  const items = (Array.isArray(source.raw) ? source.raw : [source.raw]).filter(
    (item): item is Record<string, unknown> => typeof item === "object" && item !== null,
  );
  const dated = items.filter((item) => DATE_FIELDS.some((field) => item[field] != null));
  if (dated.length === 0) return JSON.stringify(source.raw ?? null);
  return JSON.stringify(
    dated.map((item) => [
      ...DATE_FIELDS.map((field) => (item[field] == null ? "" : String(item[field]))),
      /마감|발표/.test(String(item.PAN_SS ?? "")),
    ]),
  );
}

/** 병합 결과의 출처가 모두 이전에도 있었고 접수기간도 그대로이면 true. */
export function hasSameSourceDates(before: NoticeSourceRef[], after: NoticeSourceRef[]): boolean {
  const known = new Map(before.map((source) => [`${source.source}:${source.externalId}`, sourceDateSignature(source)]));
  return after.every((source) => known.get(`${source.source}:${source.externalId}`) === sourceDateSignature(source));
}
