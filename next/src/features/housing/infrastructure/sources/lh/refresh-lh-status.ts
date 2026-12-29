import type { IsoDate } from "@/common/domain/date";
import type { NoticeRepository } from "@/features/housing/application/ports/notice-repository";
import { unionApplicationPeriods } from "@/features/housing/infrastructure/sources/crawlers/board-text";
import {
  isLhOfficiallyClosed,
  parseLhApplicationPeriod,
  parseLhOfficialStatus,
  readLhWinnerAnnouncementDate,
} from "./lh-status";

/** LH 상세 여러 회차를 합쳐 읽은 결과 */
export interface LhOfficialDetail {
  incomplete: boolean; // 조회에 실패했거나 상태를 못 읽은 회차가 있으면 true
  closed: boolean; // 모든 회차가 접수마감이면 true
  period: { start: IsoDate | null; end: IsoDate | null } | null; // 열린 회차(없으면 마감 회차)의 접수기간
  winner: IsoDate | null | undefined; // 당첨자 발표일. 9999 이면 null, 판단할 수 없으면 undefined
}

/** LH 공고의 모든 회차 상세를 읽어 공식 상태·접수기간·당첨자 발표일을 정리한다. */
export async function readLhOfficialDetail(
  id: string,
  urls: string[],
  getText: (url: string) => Promise<string>,
  onWarn?: (message: string) => void,
): Promise<LhOfficialDetail> {
  let incomplete = false;
  const openHtml: string[] = [];
  const closedHtml: string[] = [];
  const winnerDates = new Set<IsoDate>();
  let sawSentinelWinner = false;
  for (const url of urls) {
    try {
      const html = await getText(url);
      const winner = readLhWinnerAnnouncementDate(html);
      if (winner.date) winnerDates.add(winner.date);
      else if (winner.found) sawSentinelWinner = true;
      if (!parseLhOfficialStatus(html)) incomplete = true;
      else if (isLhOfficiallyClosed(html)) closedHtml.push(html);
      else openHtml.push(html);
    } catch (error) {
      incomplete = true;
      onWarn?.(`[lh] 공식 공고상태 조회 실패 (${id}): ${error instanceof Error ? error.message : String(error)}`);
    }
  }
  if (incomplete) return { incomplete, closed: false, period: null, winner: undefined };
  const [onlyWinner] = winnerDates;
  return {
    incomplete,
    closed: closedHtml.length > 0 && openHtml.length === 0,
    period: officialApplicationPeriod(openHtml.length > 0 ? openHtml : closedHtml),
    winner: winnerDates.size === 1 ? onlyWinner : winnerDates.size === 0 && sawSentinelWinner ? null : undefined,
  };
}

/** LH 상세 페이지의 공식 공고상태·접수기간으로 목록 API 지연을 보정한다. */
export class RefreshLhOfficialStatus {
  constructor(
    private readonly repo: NoticeRepository,
    private readonly getText: (url: string) => Promise<string>,
    private readonly onWarn?: (message: string) => void,
  ) {}

  /** LH 공고 상세를 읽어 공식 접수기간·당첨자발표일을 맞추고, 모든 회차가 접수마감이면 닫는다. */
  async execute(today: IsoDate): Promise<void> {
    const targets = (await this.repo.listLhStatusTargets?.(today)) ?? [];
    const closedIds: string[] = [];
    const reopenIds: string[] = [];
    for (const target of targets) {
      const detail = await readLhOfficialDetail(target.id, target.urls, this.getText, this.onWarn);
      if (detail.incomplete) continue;
      if (detail.winner !== undefined) await this.repo.applyOfficialWinnerDate?.(target.id, detail.winner);
      const current = await this.repo.findById(target.id);
      let end = current?.applicationEnd ?? null;
      if (detail.period) {
        end = detail.period.end ?? end;
        await this.repo.applyOfficialPeriod?.(target.id, detail.period.start ?? current?.applicationStart ?? null, end);
      }
      if (detail.closed && (!end || end >= today)) closedIds.push(target.id);
      else if (!detail.closed && current?.receptionClosed) reopenIds.push(target.id);
    }
    if (closedIds.length > 0) await this.repo.closeNoticeIds?.(closedIds, today);
    if (reopenIds.length > 0) await this.repo.reopenNoticeIds?.(reopenIds);
  }
}

/** 공식 상세에서 접수 기간을 읽는다. 회차가 여러 개면 가장 이른 시작과 가장 늦은 마감을 쓴다. */
function officialApplicationPeriod(
  htmls: string[],
): { start: IsoDate | null; end: IsoDate | null } | null {
  const period = unionApplicationPeriods(htmls.map((html) => parseLhApplicationPeriod(html)));
  if (period.start || period.end) return period;
  return null;
}
