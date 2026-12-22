import { httpGetBytes, httpGetText, sleep } from "../http/http";
import { ALLOW_ALL, parseRobots, type RobotsPolicy } from "./robots";

/** robots.txt 에 의해 크롤이 금지된 URL. */
export class RobotsDisallowedError extends Error {
  constructor(url: string) {
    super(`robots.txt 가 접근을 금지합니다: ${url}`);
    this.name = "RobotsDisallowedError";
  }
}

/** 크롤러가 가져온 텍스트(HTML·JSON). */
export type FetchText = ((url: string) => Promise<string>) & {
  bytes?: FetchBytes; // 첨부 바이트 조회
};

/** 크롤러가 가져온 첨부 바이트. */
export type FetchBytes = (url: string) => Promise<Uint8Array>;

/** 크롤 fetcher 지연·User-Agent. */
export interface CrawlFetcherOptions {
  userAgent: string; // User-Agent
  /** 같은 호스트에 대한 요청 간 최소 간격(ms) */
  delayMs: number; // 같은 호스트에 대한 요청 간 최소 간격(ms)
  /** 테스트용 저수준 GET 대체 */
  rawGet?: (url: string, headers: Record<string, string>) => Promise<string>; // 테스트용 저수준 GET 대체
  /** 테스트용 저수준 바이트 GET 대체 */
  rawGetBytes?: (url: string, headers: Record<string, string>) => Promise<Uint8Array>; // 테스트용 저수준 바이트 GET 대체
  encoding?: string; // 문자 인코딩
  signal?: AbortSignal; // 중단 신호
  /**
   * robots.txt 확인을 건너뛸 호스트(명시적으로 허용한 경우만). 기본은 비어 있어 모든 호스트의 robots.txt 를 따른다.
   * User-Agent 를 속이지 않고, 요청 간격(delayMs)도 그대로 적용된다.
   */
  ignoreRobotsHosts?: string[]; // robots 무시 호스트
  onRobotsIgnored?: (host: string) => void; // robots 무시 콜백
}

/**
 * 예의 바른 크롤링용 fetcher:
 *  - robots.txt 확인(호스트별 1회 캐시) 후 금지된 경로는 요청하지 않는다
 *  - 호스트별 최소 요청 간격 유지
 *  - 같은 실행 안에서 동일 URL 은 캐시
 */
export function createCrawlFetcher(options: CrawlFetcherOptions): FetchText {
  const cache = new Map<string, string>();
  const byteCache = new Map<string, Uint8Array>();
  const robotsByOrigin = new Map<string, Promise<RobotsPolicy>>();
  const lastRequestAt = new Map<string, number>();
  const headers = { "User-Agent": options.userAgent, Accept: "text/html,application/xhtml+xml" };
  const byteHeaders = { "User-Agent": options.userAgent, Accept: "*/*" };

  const rawGet =
    options.rawGet ??
    ((url: string, h: Record<string, string>) =>
      httpGetText(url, { headers: h, encoding: options.encoding, signal: options.signal, retries: 1 })); // httpGetText
  const rawGetBytes =
    options.rawGetBytes ??
    ((url: string, h: Record<string, string>) => httpGetBytes(url, { headers: h, signal: options.signal, retries: 1 })); // httpGetBytes

  async function throttle(host: string): Promise<void> {
    const last = lastRequestAt.get(host) ?? 0;
    const wait = last + options.delayMs - Date.now();
    if (wait > 0) await sleep(wait);
    lastRequestAt.set(host, Date.now());
  }

  const ignored = new Set((options.ignoreRobotsHosts ?? []).map((h) => h.trim().toLowerCase()).filter(Boolean));

  async function loadRobots(origin: string, host: string): Promise<RobotsPolicy> {
    if (ignored.has(host.toLowerCase())) {
      options.onRobotsIgnored?.(host);
      return ALLOW_ALL;
    }
    try {
      await throttle(host);
      const text = await rawGet(`${origin}/robots.txt`, headers);
      // 일부 사이트는 robots.txt 경로에 HTML(404 페이지)을 돌려준다 → 허용으로 간주
      if (/<html/i.test(text.slice(0, 500))) return ALLOW_ALL;
      return parseRobots(text, options.userAgent);
    } catch {
      return ALLOW_ALL;
    }
  }

  async function ensureAllowed(url: string): Promise<void> {
    const u = new URL(url);
    let policy = robotsByOrigin.get(u.origin);
    if (!policy) {
      policy = loadRobots(u.origin, u.host);
      robotsByOrigin.set(u.origin, policy);
    }
    if (!(await policy).isAllowed(`${u.pathname}${u.search}`)) throw new RobotsDisallowedError(url);
    await throttle(u.host);
  }

  const fetchText: FetchText = async (url: string) => {
    const cached = cache.get(url);
    if (cached !== undefined) return cached;
    await ensureAllowed(url);
    const text = await rawGet(url, headers);
    cache.set(url, text);
    return text;
  };

  fetchText.bytes = async (url: string) => {
    const cached = byteCache.get(url);
    if (cached !== undefined) return cached;
    await ensureAllowed(url);
    const bytes = await rawGetBytes(url, byteHeaders);
    byteCache.set(url, bytes);
    return bytes;
  };

  return fetchText;
}
