/** 기관 첫 화면만 가리키는 주소. 공개 화면·API 에서 숨긴다. */
const HOMEPAGE_URLS = new Set([
  "https://www.gov.kr",
  "http://www.gov.kr",
  "https://www.molit.go.kr",
  "http://www.molit.go.kr",
  "https://www.120.go.kr",
  "http://www.120.go.kr",
  "https://www.epost.go.kr",
  "http://www.epost.go.kr",
  "https://www.seoul.go.kr",
  "http://www.seoul.go.kr",
]);

/** 기관 첫 화면 URL 은 안내 링크로 쓰지 않는다. */
export function displayCatalogUrl(url: string | null): string | null {
  if (!url) return null;
  const normalized = url.trim().replace(/\/$/, "");
  return HOMEPAGE_URLS.has(normalized) ? null : url;
}
