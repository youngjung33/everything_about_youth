import { isRecord, str } from "@/common/infrastructure/http/mapping";

/** LH 청약플러스 상세 주소이면 true. */
export function isLhApplyUrl(url: string | null): url is string {
  return Boolean(url && url.includes("apply.lh.or.kr"));
}

/** 마이홈 원본에 적힌 기관 원문 주소. 없으면 null. */
export function agencyUrlFromRaw(raw: unknown): string | null {
  const item = Array.isArray(raw) ? raw[0] : raw;
  return isRecord(item) ? str(item, "pcUrl", "mobileUrl") : null;
}
