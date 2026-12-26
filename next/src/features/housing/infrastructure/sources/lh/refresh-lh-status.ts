import type { IsoDate } from "@/common/domain/date";
import type { NoticeRepository } from "@/features/housing/application/ports/notice-repository";
import { unionApplicationPeriods } from "@/features/housing/infrastructure/sources/crawlers/board-text";
import {
  isLhOfficiallyClosed,
  parseLhApplicationPeriod,
  parseLhOfficialStatus,
  readLhWinnerAnnouncementDate,
} from "./lh-status";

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
    for (const target of targets) {
      let sawOpen = false;
      let sawClosed = false;
      let incomplete = false;
      const openHtml: string[] = [];
      const closedHtml: string[] = [];
      const winnerDates = new Set<IsoDate>();
      let sawWinnerLabel = false;
      let sawSentinelWinner = false;
      for (const url of target.urls) {
        try {
          const html = await this.getText(url);
          const winner = readLhWinnerAnnouncementDate(html);
          if (winner.found) {
            sawWinnerLabel = true;
            if (winner.date) winnerDates.add(winner.date);
            else sawSentinelWinner = true;
          }
          const status = parseLhOfficialStatus(html);
          if (!status) {
            incomplete = true;
            continue;
          }
          if (isLhOfficiallyClosed(html)) {
            sawClosed = true;
            closedHtml.push(html);
          } else {
            sawOpen = true;
            openHtml.push(html);
          }
        } catch (error) {
          incomplete = true;
          this.onWarn?.(`[lh] 공식 공고상태 조회 실패 (${target.id}): ${error instanceof Error ? error.message : String(error)}`);
        }
      }
      if (!incomplete && winnerDates.size === 1) {
        await this.repo.applyOfficialWinnerDate?.(target.id, [...winnerDates][0]!);
      } else if (!incomplete && sawWinnerLabel && winnerDates.size === 0 && sawSentinelWinner) {
        await this.repo.applyOfficialWinnerDate?.(target.id, null);
      }
      const current = incomplete ? null : await this.repo.findById(target.id);
      let end = current?.applicationEnd ?? null;
      if (!incomplete) {
        const period = officialApplicationPeriod(sawOpen ? openHtml : closedHtml);
        if (period) {
          end = period.end ?? current?.applicationEnd ?? null;
          await this.repo.applyOfficialPeriod?.(
            target.id,
            period.start ?? current?.applicationStart ?? null,
            end,
          );
        }
      }
      if (!(sawClosed && !sawOpen && !incomplete)) continue;
      if (!end || end >= today) closedIds.push(target.id);
    }
    if (closedIds.length > 0) await this.repo.closeNoticeIds?.(closedIds, today);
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
