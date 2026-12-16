/** 경로 없는 기관 첫 화면. 안내 링크로 저장하지 않는다. */
const HOMEPAGE_HOSTS = new Set([
  "gov.kr",
  "www.gov.kr",
  "molit.go.kr",
  "www.molit.go.kr",
  "120.go.kr",
  "www.120.go.kr",
  "epost.go.kr",
  "www.epost.go.kr",
  "seoul.go.kr",
  "www.seoul.go.kr",
  "iros.go.kr",
  "www.iros.go.kr",
  "khug.or.kr",
  "www.khug.or.kr",
  "kepco.co.kr",
  "www.kepco.co.kr",
  "epr.or.kr",
  "www.epr.or.kr",
]);

/** 기관 첫 화면이면 null. 경로가 있는 서비스 주소는 그대로 둔다. */
export function catalogUrl(url: string | null): string | null {
  if (!url) return null;
  const trimmed = url.trim();
  if (!trimmed) return null;
  let parsed: URL;
  try {
    parsed = new URL(trimmed);
  } catch {
    return null;
  }
  const path = parsed.pathname.replace(/\/+$/, "");
  if (HOMEPAGE_HOSTS.has(parsed.hostname.toLowerCase()) && path === "") return null;
  return trimmed;
}
