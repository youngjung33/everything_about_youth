import { SourceSkippedError, type NoticeSourcePort, type SourceAvailability, type SourceContext } from "@/features/housing/application/ports/notice-source";
import { todayInKst, type IsoDate } from "@/common/domain/date";
import { parseHousingType, parseSupplyType, refineSupplyType, type SourceId, type SupplyType } from "@/features/housing/domain/enums";
import type { NoticeDraft } from "@/features/housing/domain/notice";
import type { Region, Sido } from "@/common/domain/region";
import {
  extractAnnouncementDate,
  extractApplicationPeriod,
  extractEligibilityExcerpt,
  extractHouseholds,
  extractWinnerAnnouncementDate,
  isRecruitmentTitle,
  looksLikeDroppedRecruitment,
} from "./board-text";
import { extractDocumentText } from "@/common/infrastructure/crawler/pdf-text";
import { RobotsDisallowedError, type FetchBytes, type FetchText } from "@/common/infrastructure/crawler/crawl-fetcher";
import type { BoardAttachment } from "./board-attachments";

/** 게시판 목록 한 행. */
export interface BoardRow {
  externalId: string; // 원본 외부 id
  title: string; // 게시글 제목
  postedDate: IsoDate | null; // 게시일
  detailUrl: string; // 상세 URL
  applicationStart?: IsoDate | null; // 목록에 있는 접수 시작일
  applicationEnd?: IsoDate | null; // 목록에 있는 접수 마감일
  closed?: boolean; // 목록 상태가 접수마감이면 true
  sigungu?: string | null; // 목록에 있는 시·군·구
}

/** 게시판 상세. */
export interface BoardDetail {
  /** 본문 텍스트(공백 정리 전) */
  text: string; // 본문 텍스트(공백 정리 전)
}

/** 소스(공사)별로 달라지는 부분. 나머지(수집 순서, 필터, 정규화)는 BoardCrawlerSource 가 공통 처리한다. */
export interface BoardStrategy {
  id: SourceId; // 크롤 소스 id
  label: string; // 화면 이름
  organization: string; // 공고를 올린 공사
  sido: Sido; // 시·도
  /** 게시판 목록 URL 생성기들 (카테고리별) */
  lists: Array<{ maxPages: number; url: (page: number) => string }>; // 게시판 목록 URL 생성기들 (카테고리별)
  parseList(html: string, listUrl: string): BoardRow[]; // 목록 HTML 에서 행을 읽는다
  parseDetail(html: string): BoardDetail; // 상세 HTML 에서 본문을 읽는다
  parseAttachments?(html: string, detailUrl: string): BoardAttachment[]; // 상세 HTML 에서 공개 첨부를 읽는다
  guessSigungu?(title: string): string | null; // 제목으로 시·군·구를 추정한다
  /** 제목 기반 공급유형 보정 (공사별 고유 명칭) */
  resolveSupplyType?(title: string): SupplyType | null; // 제목 기반 공급유형 보정 (공사별 고유 명칭)
}

/** 게시판 크롤러 옵션. */
export interface BoardCrawlerOptions {
  fetchText: FetchText; // 본문 텍스트 조회
  fetchBytes?: FetchBytes; // 첨부 바이트 조회
  /** 오늘로부터 며칠 전 게시글까지 볼지 */
  lookbackDays?: number; // 오늘로부터 며칠 전 게시글까지 볼지
  /** 접수기간을 알 수 없는 글을 유효한 것으로 볼 최대 경과일 */
  undatedMaxAgeDays?: number; // 접수기간을 알 수 없는 글을 유효한 것으로 볼 최대 경과일
  onWarn?: (message: string) => void; // 경고 콜백
}

/** 로그 한 줄에 적을 제목 수 */
const WARN_TITLES = 5;

/** 사람이 확인할 제목을 한 줄로 줄인다. */
function summarizeTitles(titles: string[]): string {
  const shown = titles.slice(0, WARN_TITLES).join(" / ");
  return titles.length > WARN_TITLES ? `${shown} 외 ${titles.length - WARN_TITLES}건` : shown;
}

function shiftDays(date: IsoDate, days: number): IsoDate {
  const d = new Date(`${date}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

/** 공사별 규칙 → 제목 → 본문 앞부분 순으로 공급유형을 정하고 청년 규칙으로 보정한다. */
export function resolveBoardSupplyType(strategy: Pick<BoardStrategy, "resolveSupplyType">, title: string, text: string): SupplyType {
  let supplyType = strategy.resolveSupplyType?.(title) ?? parseSupplyType(title);
  if (supplyType === "other") supplyType = parseSupplyType(`${title} ${text.slice(0, 400)}`);
  return refineSupplyType(supplyType, title);
}

/** 게시판 크롤러 수집 소스. */
export class BoardCrawlerSource implements NoticeSourcePort {
  readonly id: SourceId;
  readonly label: string;

  constructor(
    private readonly strategy: BoardStrategy,
    private readonly options: BoardCrawlerOptions,
  ) {
    this.id = strategy.id;
    this.label = strategy.label;
  }

  checkAvailability(): SourceAvailability {
    return { available: true };
  }

  async fetchNotices(ctx: SourceContext): Promise<NoticeDraft[]> {
    const { strategy, options } = this;
    const today = todayInKst(new Date(ctx.fetchedAt));
    const cutoff = shiftDays(today, -(options.lookbackDays ?? 120));
    const undatedCutoff = shiftDays(today, -(options.undatedMaxAgeDays ?? 90));

    const rows = new Map<string, BoardRow>();
    const dropped = new Set<string>(); // 버렸지만 모집공고로 보이는 제목
    for (const list of strategy.lists) {
      for (let page = 1; page <= list.maxPages; page++) {
        const listUrl = list.url(page);
        let html: string;
        try {
          html = await options.fetchText(listUrl);
        } catch (e) {
          // robots.txt 가 막은 사이트는 실패가 아니라 "건너뜀"으로 다룬다.
          if (e instanceof RobotsDisallowedError) throw new SourceSkippedError(e.message);
          throw e;
        }
        const pageRows = strategy.parseList(html, listUrl);
        if (pageRows.length === 0) break;
        for (const row of pageRows) {
          const rollingOpen = !row.closed && row.applicationEnd === null;
          if (row.postedDate && row.postedDate < cutoff && !rollingOpen) continue;
          if (!isRecruitmentTitle(row.title)) {
            if (looksLikeDroppedRecruitment(row.title)) dropped.add(row.title.replace(/\s+/g, " ").trim());
            continue;
          }
          rows.set(row.externalId, row);
        }
        // 최신순 정렬 가정: 마지막 글이 기준일보다 오래되면 다음 페이지는 볼 필요 없음
        const last = pageRows[pageRows.length - 1]!;
        if (last.postedDate && last.postedDate < cutoff) break;
      }
    }

    if (dropped.size > 0) {
      options.onWarn?.(`[${strategy.id}] 모집공고로 보이지만 제외한 글 ${dropped.size}건: ${summarizeTitles([...dropped])}`);
    }

    const drafts: NoticeDraft[] = [];
    const undated: string[] = []; // 접수기간을 못 읽은 채 남긴 제목
    for (const row of rows.values()) {
      try {
        const html = await options.fetchText(row.detailUrl);
        const detail = strategy.parseDetail(html);
        const text = await this.withAttachments(strategy, html, row.detailUrl, detail.text);
        const draft = this.toDraft(row, { text }, ctx.fetchedAt, today, undatedCutoff);
        if (!draft) continue;
        drafts.push(draft);
        if (!draft.applicationStart && !draft.applicationEnd) undated.push(draft.title);
      } catch (e) {
        // 상세 한 건의 실패가 전체 수집을 막지 않는다.
        options.onWarn?.(`[${strategy.id}] 상세 조회 실패 ${row.detailUrl}: ${e instanceof Error ? e.message : String(e)}`);
      }
    }
    if (undated.length > 0) {
      options.onWarn?.(`[${strategy.id}] 접수기간을 읽지 못했습니다 ${undated.length}건: ${summarizeTitles(undated)}`);
    }
    return drafts;
  }

  private async withAttachments(
    strategy: BoardStrategy,
    html: string,
    detailUrl: string,
    text: string,
  ): Promise<string> {
    const fetchBytes = this.options.fetchBytes ?? this.options.fetchText.bytes;
    if (!fetchBytes || !strategy.parseAttachments) return text;
    if (extractApplicationPeriod(text).end) return text;
    const parts = [text];
    for (const file of strategy.parseAttachments(html, detailUrl)) {
      try {
        const bytes = await fetchBytes(file.url);
        const extracted = extractDocumentText(bytes, file.filename);
        if (!extracted) continue;
        parts.push(extracted);
        if (extractApplicationPeriod(extracted).end) break;
      } catch (e) {
        this.options.onWarn?.(`[${strategy.id}] 첨부 조회 실패 ${file.url}: ${e instanceof Error ? e.message : String(e)}`);
      }
    }
    return parts.join(" ");
  }

  private toDraft(row: BoardRow, detail: BoardDetail, fetchedAt: string, _today: IsoDate, undatedCutoff: IsoDate): NoticeDraft | null {
    const { strategy } = this;
    const parsed = extractApplicationPeriod(detail.text);
    const start = parsed.start ?? row.applicationStart ?? null;
    const end = parsed.end ?? row.applicationEnd ?? null;
    const receptionClosed = Boolean(row.closed);

    // 접수기간을 알 수 없는 글은 오래되었으면 이미 끝난 것으로 보고 버린다.
    if (!end && !start && row.postedDate && row.postedDate < undatedCutoff) return null;

    const supplyType = resolveBoardSupplyType(strategy, row.title, detail.text);

    const housing = parseHousingType(row.title);
    const sigungu = row.sigungu ?? strategy.guessSigungu?.(row.title) ?? null;
    const region: Region = { sido: strategy.sido, sigungu };

    return {
      title: row.title.replace(/\s+/g, " ").trim(),
      organization: strategy.organization,
      supplyType,
      housingTypes: housing === "other" ? [] : [housing],
      regions: [region],
      applicationStart: start,
      applicationEnd: end,
      receptionClosed,
      announcementDate: extractAnnouncementDate(detail.text) ?? row.postedDate,
      winnerAnnouncementDate: extractWinnerAnnouncementDate(detail.text),
      totalHouseholds: extractHouseholds(detail.text),
      eligibilityText: extractEligibilityExcerpt(detail.text),
      url: row.detailUrl,
      complexes: [],
      sources: [
        {
          source: strategy.id,
          externalId: row.externalId,
          url: row.detailUrl,
          raw: { title: row.title, postedDate: row.postedDate, excerpt: detail.text.replace(/\s+/g, " ").trim().slice(0, 1500) },
          fetchedAt,
        },
      ],
    };
  }
}

