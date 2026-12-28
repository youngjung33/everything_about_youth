import type { IsoDate } from "@/common/domain/date";
import { extractDocumentText } from "@/common/infrastructure/crawler/pdf-text";
import type { FetchText } from "@/common/infrastructure/crawler/crawl-fetcher";
import type { NoticeRepository } from "@/features/housing/application/ports/notice-repository";
import { normalizeTitle } from "@/features/housing/domain/identity";
import {
  extractApplicationPeriod,
  htmlToPlain,
} from "@/features/housing/infrastructure/sources/crawlers/board-text";

const SKIP_FILE = /cvplFileDownload\.do/i;
const FILE_HREF = /href=["']([^"']+(?:fileDownload|\.pdf|\.hwp|\.hwpx|download\.do)[^"']*)["']/gi;
const NOTICE_VIEW = /notice_view\(['"](\d+)['"]\)[^>]*>([^<]+)/gi;
const OPEN_URL = /window\.open\(['"](https?:[^'"]+)['"]\)/gi;
const LIST_PATH = /(?:href=["']|url\s*:\s*["'])([^"']*notice_list\.jsp[^"']*)/gi;

/** 마이홈 날짜가 실제 접수와 다를 때 공식 원문 기간으로 고친다. */
export class RefreshOfficialApplicationPeriod {
  private readonly pages: OfficialPageReader;

  constructor(
    private readonly repo: NoticeRepository,
    getText: FetchText,
    private readonly onWarn?: (message: string) => void,
  ) {
    this.pages = new OfficialPageReader(getText, onWarn);
  }

  /** 공식 원문에서 접수 기간을 읽은 공고만 날짜를 바꾼다. 조회 실패·미확인은 그대로 둔다. */
  async execute(_today: IsoDate): Promise<void> {
    const targets = (await this.repo.listOfficialPeriodTargets?.(_today)) ?? [];
    for (const target of targets) {
      try {
        const { period } = await this.pages.read(target.title, target.urls);
        if (!period?.end) continue;
        await this.repo.applyOfficialPeriod?.(target.id, period.start, period.end);
      } catch (error) {
        this.onWarn?.(
          `[myhome] 공식 접수기간 조회 실패 (${target.id}): ${error instanceof Error ? error.message : String(error)}`,
        );
      }
    }
  }
}

/** 원문을 따라가며 이미 본 주소와 조회 실패 여부를 기록한다. */
interface PageWalk {
  seen: Set<string>; // 이미 연 주소
  failed: boolean; // 한 번이라도 조회에 실패했으면 true
}

/** 기관 원문과 거기서 이어지는 공지·첨부에서 접수기간을 읽는다. */
export class OfficialPageReader {
  constructor(
    private readonly getText: FetchText,
    private readonly onWarn?: (message: string) => void,
  ) {}

  /** 기간을 못 찾았을 때 failed 가 true 이면 "기간 없음"이 아니라 "모름"이다. */
  async read(
    title: string,
    urls: string[],
  ): Promise<{ period: { start: IsoDate | null; end: IsoDate | null } | null; failed: boolean }> {
    const walk: PageWalk = { seen: new Set(), failed: false };
    for (const url of urls) {
      const found = await this.periodFromUrl(title, url, walk);
      if (found?.end) return { period: found, failed: walk.failed };
    }
    return { period: null, failed: walk.failed };
  }

  private async periodFromUrl(
    title: string,
    url: string,
    walk: PageWalk,
  ): Promise<{ start: IsoDate | null; end: IsoDate | null } | null> {
    if (!url || walk.seen.has(url) || url.startsWith("javascript:")) return null;
    walk.seen.add(url);
    let html: string;
    try {
      html = await this.getText(url);
    } catch (error) {
      walk.failed = true;
      this.onWarn?.(`[myhome] 공식 페이지 조회 실패 ${url}: ${error instanceof Error ? error.message : String(error)}`);
      return null;
    }

    const fromPage = extractApplicationPeriod(htmlToPlain(html));
    if (fromPage.end) return fromPage;

    const fromFile = await this.periodFromAttachments(html, url, walk);
    if (fromFile?.end) return fromFile;

    for (const opened of matchAll(html, OPEN_URL)) {
      const nested = await this.periodFromUrl(title, opened, walk);
      if (nested?.end) return nested;
    }

    if (isHomepage(url)) {
      const followed = await this.periodFromNoticeBoard(title, url, html, walk);
      if (followed?.end) return followed;
    }
    return null;
  }

  private async periodFromAttachments(
    html: string,
    pageUrl: string,
    walk: PageWalk,
  ): Promise<{ start: IsoDate | null; end: IsoDate | null } | null> {
    const fetchBytes = this.getText.bytes;
    if (!fetchBytes) return null;
    const files = matchAll(html, FILE_HREF)
      .map((href) => absolutize(href, pageUrl))
      .filter((href) => href && !SKIP_FILE.test(href))
      .slice(0, 2);
    for (const fileUrl of files) {
      try {
        const bytes = await fetchBytes(fileUrl);
        const text = extractDocumentText(bytes, fileUrl);
        if (!text) continue;
        const period = extractApplicationPeriod(text);
        if (period.end) return period;
      } catch (error) {
        walk.failed = true;
        this.onWarn?.(
          `[myhome] 공식 첨부 조회 실패 ${fileUrl}: ${error instanceof Error ? error.message : String(error)}`,
        );
      }
    }
    return null;
  }

  private async periodFromNoticeBoard(
    title: string,
    homepage: string,
    html: string,
    walk: PageWalk,
  ): Promise<{ start: IsoDate | null; end: IsoDate | null } | null> {
    const origin = new URL(homepage).origin;
    const lists = new Set<string>();
    for (const path of matchAll(html, LIST_PATH)) lists.add(absolutize(path, homepage));
    if (lists.size === 0 && new URL(homepage).host.includes("auc.or.kr")) {
      lists.add(`${origin}/jsp/guser/notice_list.jsp`);
    }

    for (const listUrl of lists) {
      if (walk.seen.has(listUrl)) continue;
      walk.seen.add(listUrl);
      let listHtml: string;
      try {
        listHtml = await this.getText(listUrl);
      } catch (error) {
        walk.failed = true;
        this.onWarn?.(
          `[myhome] 공지 목록 조회 실패 ${listUrl}: ${error instanceof Error ? error.message : String(error)}`,
        );
        continue;
      }
      for (const detailUrl of matchingDetailUrls(listHtml, origin, title)) {
        const period = await this.periodFromUrl(title, detailUrl, walk);
        if (period?.end) return period;
      }
    }
    return null;
  }
}

function isHomepage(url: string): boolean {
  try {
    const parsed = new URL(url);
    return parsed.pathname === "/" || parsed.pathname === "";
  } catch {
    return false;
  }
}

function matchAll(text: string, pattern: RegExp): string[] {
  return [...text.matchAll(pattern)].map((match) => match[1] ?? "").filter(Boolean);
}

function absolutize(href: string, base: string): string {
  try {
    return new URL(href.replace(/&amp;/g, "&"), base).toString();
  } catch {
    return "";
  }
}

function matchingDetailUrls(listHtml: string, origin: string, title: string): string[] {
  const urls: string[] = [];
  for (const match of listHtml.matchAll(NOTICE_VIEW)) {
    const id = match[1];
    const rowTitle = match[2] ?? "";
    if (!id || !similarTitle(title, rowTitle)) continue;
    urls.push(`${origin}/jsp/guser/notice_view.jsp?Noticeid=${id}`);
  }
  for (const match of listHtml.matchAll(/href=["']([^"']+)["'][^>]*>([^<]{6,})</gi)) {
    const href = match[1] ?? "";
    const rowTitle = match[2] ?? "";
    if (!similarTitle(title, rowTitle) || href.startsWith("javascript:")) continue;
    const url = absolutize(href, origin);
    if (url) urls.push(url);
  }
  return [...new Set(urls)];
}

function similarTitle(noticeTitle: string, rowTitle: string): boolean {
  const left = normalizeTitle(noticeTitle);
  const right = normalizeTitle(rowTitle);
  if (!left || !right) return false;
  if (left.includes(right) || right.includes(left)) return true;
  const keys = distinctiveKeys(noticeTitle);
  return keys.length > 0 && keys.every((key) => right.includes(normalizeTitle(key)));
}

function distinctiveKeys(title: string): string[] {
  const compact = title.replace(/\s+/g, "");
  return [...compact.matchAll(/[가-힣]{2,}\d+차|[가-힣]{2,}초교|[A-Za-z]?\d+BL/gi)].map((match) => match[0]!);
}
