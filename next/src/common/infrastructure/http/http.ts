/** 지정한 밀리초만큼 기다린다. */
export const sleep = (ms: number) => new Promise<void>((resolve) => setTimeout(resolve, ms));

/** fetch 래퍼 옵션(timeout·재시도). */
export interface HttpOptions {
  headers?: Record<string, string>; // HTTP 헤더
  timeoutMs?: number; // 제한 시간(ms)
  retries?: number; // 재시도 횟수
  retryDelayMs?: number; // 재시도 대기(ms)
  signal?: AbortSignal; // 중단 신호
  /** 응답 본문 디코딩 인코딩 (기본 utf-8). 구형 한국 사이트는 "euc-kr" */
  encoding?: string; // 응답 본문 디코딩 인코딩 (기본 utf-8). 구형 한국 사이트는 "euc-kr"
}

/** HTTP 상태·본문을 담는 fetch 오류. */
export class HttpError extends Error {
  constructor(
    message: string,
    readonly status?: number,
  ) {
    super(message);
    this.name = "HttpError";
  }
}

/** 서비스키 등 민감값을 로그/에러에서 가린다. */
export function redactUrl(url: string): string {
  return url.replace(/(serviceKey|ServiceKey|authKey)=[^&]+/g, "$1=***");
}

/** 타임아웃과 지수 백오프 재시도를 가진 GET. 본문을 텍스트로 반환한다. */
export async function httpGetText(url: string, options: HttpOptions = {}): Promise<string> {
  const { timeoutMs = 20_000, retries = 2, retryDelayMs = 800 } = options;
  let lastError: unknown;

  for (let attempt = 0; attempt <= retries; attempt++) {
    const timeout = AbortSignal.timeout(timeoutMs);
    const signal = options.signal ? AbortSignal.any([options.signal, timeout]) : timeout;
    try {
      const res = await fetch(url, { headers: options.headers, signal });
      if (!res.ok) {
        // 4xx(429 제외)는 재시도해도 의미 없음
        const retryable = res.status === 429 || res.status >= 500;
        const err = new HttpError(`HTTP ${res.status} ${redactUrl(url)}`, res.status);
        if (!retryable) throw Object.assign(err, { fatal: true });
        throw err;
      }
      const buf = await res.arrayBuffer();
      return new TextDecoder(options.encoding ?? "utf-8").decode(buf);
    } catch (e) {
      lastError = e;
      if ((e as { fatal?: boolean }).fatal || options.signal?.aborted) break;
      if (attempt < retries) await sleep(retryDelayMs * 2 ** attempt);
    }
  }
  if (lastError instanceof HttpError) throw lastError;
  const message = lastError instanceof Error ? lastError.message : String(lastError);
  throw new HttpError(`요청 실패 ${redactUrl(url)}: ${message}`);
}

/** 첨부 파일 최대 크기(바이트). */
export const MAX_DOWNLOAD_BYTES = 16 * 1024 * 1024;

/** 타임아웃과 재시도를 가진 GET. 본문을 바이트로 반환한다. */
export async function httpGetBytes(url: string, options: HttpOptions = {}): Promise<Uint8Array> {
  const { timeoutMs = 20_000, retries = 2, retryDelayMs = 800 } = options;
  let lastError: unknown;

  for (let attempt = 0; attempt <= retries; attempt++) {
    const timeout = AbortSignal.timeout(timeoutMs);
    const signal = options.signal ? AbortSignal.any([options.signal, timeout]) : timeout;
    try {
      const res = await fetch(url, { headers: options.headers, signal });
      if (!res.ok) {
        const retryable = res.status === 429 || res.status >= 500;
        const err = new HttpError(`HTTP ${res.status} ${redactUrl(url)}`, res.status);
        if (!retryable) throw Object.assign(err, { fatal: true });
        throw err;
      }
      const buf = new Uint8Array(await res.arrayBuffer());
      if (buf.byteLength > MAX_DOWNLOAD_BYTES) throw Object.assign(new HttpError(`첨부 상한 ${redactUrl(url)}`), { fatal: true });
      return buf;
    } catch (e) {
      lastError = e;
      if ((e as { fatal?: boolean }).fatal || options.signal?.aborted) break;
      if (attempt < retries) await sleep(retryDelayMs * 2 ** attempt);
    }
  }
  if (lastError instanceof HttpError) throw lastError;
  const message = lastError instanceof Error ? lastError.message : String(lastError);
  throw new HttpError(`요청 실패 ${redactUrl(url)}: ${message}`);
}

/** 타임아웃과 지수 백오프 재시도를 가진 POST. 본문을 텍스트로 반환한다. */
export async function httpPostText(
  url: string,
  body: Record<string, string>,
  options: HttpOptions = {},
): Promise<string> {
  const { timeoutMs = 20_000, retries = 2, retryDelayMs = 800 } = options;
  let lastError: unknown;
  const payload = new URLSearchParams(body).toString();

  for (let attempt = 0; attempt <= retries; attempt++) {
    const timeout = AbortSignal.timeout(timeoutMs);
    const signal = options.signal ? AbortSignal.any([options.signal, timeout]) : timeout;
    try {
      const res = await fetch(url, {
        method: "POST",
        headers: {
          "Content-Type": "application/x-www-form-urlencoded; charset=UTF-8",
          ...options.headers,
        },
        body: payload,
        signal,
      });
      if (!res.ok) {
        const retryable = res.status === 429 || res.status >= 500;
        const err = new HttpError(`HTTP ${res.status} ${redactUrl(url)}`, res.status);
        if (!retryable) throw Object.assign(err, { fatal: true });
        throw err;
      }
      const buf = await res.arrayBuffer();
      return new TextDecoder(options.encoding ?? "utf-8").decode(buf);
    } catch (e) {
      lastError = e;
      if ((e as { fatal?: boolean }).fatal || options.signal?.aborted) break;
      if (attempt < retries) await sleep(retryDelayMs * 2 ** attempt);
    }
  }
  if (lastError instanceof HttpError) throw lastError;
  const message = lastError instanceof Error ? lastError.message : String(lastError);
  throw new HttpError(`요청 실패 ${redactUrl(url)}: ${message}`);
}


