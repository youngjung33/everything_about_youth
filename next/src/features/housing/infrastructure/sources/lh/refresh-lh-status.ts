import type { IsoDate } from "@/common/domain/date";
import type { NoticeRepository } from "@/features/housing/application/ports/notice-repository";
import { isLhOfficiallyClosed, parseLhOfficialStatus } from "./lh-status";

/** LH 상세 페이지의 공식 공고상태로 목록 API 지연을 보정한다. */
export class RefreshLhOfficialStatus {
  constructor(
    private readonly repo: NoticeRepository,
    private readonly getText: (url: string) => Promise<string>,
    private readonly onWarn?: (message: string) => void,
  ) {}

  /** 아직 열린 LH 공고 상세를 읽어 모든 회차가 접수마감이면 어제 날짜로 닫는다. */
  async execute(today: IsoDate): Promise<void> {
    const targets = (await this.repo.listLhStatusTargets?.(today)) ?? [];
    const closedIds: string[] = [];
    for (const target of targets) {
      let sawOpen = false;
      let sawClosed = false;
      let incomplete = false;
      for (const url of target.urls) {
        try {
          const html = await this.getText(url);
          const status = parseLhOfficialStatus(html);
          if (!status) {
            incomplete = true;
            continue;
          }
          if (isLhOfficiallyClosed(html)) sawClosed = true;
          else sawOpen = true;
        } catch (error) {
          incomplete = true;
          this.onWarn?.(`[lh] 공식 공고상태 조회 실패 (${target.id}): ${error instanceof Error ? error.message : String(error)}`);
        }
      }
      if (sawClosed && !sawOpen && !incomplete) closedIds.push(target.id);
    }
    if (closedIds.length > 0) await this.repo.closeNoticeIds?.(closedIds, today);
  }
}
