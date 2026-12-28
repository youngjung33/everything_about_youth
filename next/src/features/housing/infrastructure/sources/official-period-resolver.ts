import type { IsoDate } from "@/common/domain/date";
import type { FetchText } from "@/common/infrastructure/crawler/crawl-fetcher";
import type { OfficialPeriodCheck, OfficialPeriodPort } from "@/features/housing/application/ports/official-period";
import type { Notice } from "@/features/housing/domain/notice";
import { readLhOfficialDetail } from "./lh/refresh-lh-status";
import { OfficialPageReader } from "./myhome/refresh-official-period";
import { agencyUrlFromRaw, isLhApplyUrl } from "./official-links";

function previousDay(date: IsoDate): IsoDate {
  const d = new Date(`${date}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() - 1);
  return d.toISOString().slice(0, 10);
}

/** LH 상세나 기관 원문에서 저장 전 공고의 공식 접수기간을 확인한다. */
export class OfficialPeriodResolver implements OfficialPeriodPort {
  private readonly pages: OfficialPageReader;

  constructor(
    private readonly getText: FetchText,
    private readonly onWarn?: (message: string) => void,
  ) {
    this.pages = new OfficialPageReader(getText, onWarn);
  }

  async check(notice: Notice, today: IsoDate): Promise<OfficialPeriodCheck> {
    const urls = [
      ...new Set(
        [notice.url, ...notice.sources.flatMap((source) => [source.url, agencyUrlFromRaw(source.raw)])].filter(
          (url): url is string => Boolean(url),
        ),
      ),
    ];
    const lhUrls = [...new Set([notice.url, ...notice.sources.map((source) => source.url)].filter(isLhApplyUrl))];
    if (lhUrls.length > 0) return this.checkLh(notice, lhUrls, today);
    if (urls.length === 0 || urls.some(isLhApplyUrl) || !notice.sources.some((source) => source.source === "myhome")) {
      return { status: "unknown" };
    }
    const { period, failed } = await this.pages.read(notice.title, urls);
    if (period?.end) return { status: "confirmed", start: period.start, end: period.end };
    return { status: failed ? "failed" : "unknown" };
  }

  private async checkLh(notice: Notice, urls: string[], today: IsoDate): Promise<OfficialPeriodCheck> {
    const detail = await readLhOfficialDetail(notice.id, urls, this.getText, this.onWarn);
    if (detail.incomplete) return { status: "failed" };
    const start = detail.period?.start ?? notice.applicationStart;
    let end = detail.period?.end ?? notice.applicationEnd;
    if (detail.closed && (!end || end >= today)) end = previousDay(today);
    if (!detail.period && !detail.closed && detail.winner === undefined) return { status: "unknown" };
    return { status: "confirmed", start, end, winner: detail.winner };
  }
}
