import { createCrawlFetcher } from "@/common/infrastructure/crawler/crawl-fetcher";
import { getCommonContainer, type CommonContainer } from "@/common/infrastructure/container";
import type { Clock, Logger } from "@/common/application/system";
import type { NoticeRepository } from "../application/ports/notice-repository";
import type { NoticeSourcePort } from "../application/ports/notice-source";
import type { SavedNoticeRepository } from "../application/ports/saved-notice-repository";
import type { SyncRunRepository } from "../application/ports/sync-run-repository";
import { KeepFreshHousingCatalog } from "../application/keep-fresh-catalog";
import { ManageSavedNotices } from "../application/use-cases/manage-saved-notices";
import { EvaluateEligibility } from "../application/use-cases/evaluate-eligibility";
import { GetNoticeDetail } from "../application/use-cases/get-notice-detail";
import { SearchNotices } from "../application/use-cases/search-notices";
import { SyncNoticesFromSource } from "../application/use-cases/sync-notices-from-source";
import { loadHousingConfig, MIN_SYNC_INTERVAL_MINUTES, type HousingConfig } from "./config";
import { createHousingRepositories } from "./create-repositories";
import { ApplyhomeSource } from "./sources/applyhome/applyhome-source";
import { BoardCrawlerSource } from "./sources/crawlers/board-crawler";
import { ghStrategy } from "./sources/crawlers/gh/gh-strategy";
import { ihStrategy } from "./sources/crawlers/ih/ih-strategy";
import { shStrategy } from "./sources/crawlers/sh/sh-strategy";
import { LhSource } from "./sources/lh/lh-source";
import { RefreshLhOfficialStatus } from "./sources/lh/refresh-lh-status";
import { OfficialPeriodResolver } from "./sources/official-period-resolver";
import { RefreshOfficialApplicationPeriod } from "./sources/myhome/refresh-official-period";
import { MyhomeSource } from "./sources/myhome/myhome-source";

/** 수집에 실패한 소스를 처음 다시 시도할 때까지의 간격 */
const RETRY_MS = 5 * 60_000;

/** 임대주택 섹션 의존성 묶음. */
export interface HousingContainer {
  config: HousingConfig; // 임대주택 환경 설정
  clock: Clock; // 현재 시각 포트
  logger: Logger; // 공통 로그 포트
  notices: NoticeRepository; // 공고 저장소
  savedNotices: SavedNoticeRepository; // 관심 공고 저장소
  syncRuns: SyncRunRepository; // 수집 실행 저장소
  /** 등록된 모든 소스 (활성 여부와 무관) */
  allSources: NoticeSourcePort[]; // 등록된 모든 소스 (활성 여부와 무관)
  searchNotices: SearchNotices; // 공고 검색 유스케이스
  getNoticeDetail: GetNoticeDetail; // 공고 상세 유스케이스
  evaluateEligibility: EvaluateEligibility; // 자격 판정 유스케이스
  manageSavedNotices: ManageSavedNotices; // 관심 공고 유스케이스
  syncNotices: SyncNoticesFromSource; // 공고 수집 유스케이스
  keepFresh: KeepFreshHousingCatalog; // 오래된 카탈로그를 다시 수집한다
}

/** 테스트·로컬용 설정 덮어쓰기 */
export interface HousingOverrides {
  config?: Partial<HousingConfig>; // 테스트에서 덮어쓸 설정
}

/** 임대주택 섹션의 의존성 조립 지점. 공통 의존성은 CommonContainer 에서 받는다. */
export function createHousingContainer(common: CommonContainer, overrides: HousingOverrides = {}): HousingContainer {
  const { clock, logger } = common;
  const config = { ...loadHousingConfig(), ...overrides.config };

  const { notices, savedNotices, syncRuns } = createHousingRepositories(common.persistence);

  const serviceKey = common.config.dataGoKrServiceKey;
  const fetchText = createCrawlFetcher({
    userAgent: common.config.crawlUserAgent,
    delayMs: common.config.crawlDelayMs,
    ignoreRobotsHosts: common.config.crawlIgnoreRobotsHosts,
    onRobotsIgnored: (host) => logger.warn(`[crawler] ${host} 의 robots.txt 확인을 건너뜁니다 (CRAWL_IGNORE_ROBOTS_HOSTS 설정)`),
  });
  const onWarn = (message: string) => logger.warn(message);

  const allSources: NoticeSourcePort[] = [
    new LhSource({ serviceKey, onWarn }),
    new MyhomeSource({ serviceKey, onWarn }),
    new ApplyhomeSource({ serviceKey, getHtml: fetchText, onWarn }),
    new BoardCrawlerSource(shStrategy, { fetchText, fetchBytes: fetchText.bytes, onWarn }),
    new BoardCrawlerSource(ihStrategy, { fetchText, fetchBytes: fetchText.bytes, onWarn }),
    new BoardCrawlerSource(ghStrategy, { fetchText, fetchBytes: fetchText.bytes, onWarn }),
  ];
  const active =
    config.enabledSources.length > 0 ? allSources.filter((s) => config.enabledSources.includes(s.id)) : allSources;

  const syncNotices = new SyncNoticesFromSource(
    active,
    notices,
    syncRuns,
    clock,
    logger,
    async (today) => {
      await new RefreshLhOfficialStatus(notices, fetchText, onWarn).execute(today);
      await new RefreshOfficialApplicationPeriod(notices, fetchText, onWarn).execute(today);
    },
    new OfficialPeriodResolver(fetchText, onWarn),
  );

  return {
    config,
    clock,
    logger,
    notices,
    savedNotices,
    syncRuns,
    allSources,
    searchNotices: new SearchNotices(notices, clock),
    getNoticeDetail: new GetNoticeDetail(notices, clock),
    evaluateEligibility: new EvaluateEligibility(clock),
    manageSavedNotices: new ManageSavedNotices(savedNotices, notices, clock),
    syncNotices,
    keepFresh: new KeepFreshHousingCatalog({
      staleMs: MIN_SYNC_INTERVAL_MINUTES * 60_000,
      retryMs: RETRY_MS,
      sources: active.map((s) => s.id),
      freshness: () => syncRuns.freshnessPerSource(),
      now: () => clock.now(),
      run: async (sourceIds) => {
        const results = await syncNotices.execute(sourceIds);
        const failed = results.filter((r) => r.status === "failed").length;
        logger.info(`[housing] 카탈로그 갱신 끝: 소스 ${results.length}개 중 실패 ${failed}개`);
      },
      logger,
    }),
  };
}

const globalKey = Symbol.for("everything_about_youth.housing-container");
type GlobalWithContainer = typeof globalThis & { [globalKey]?: HousingContainer };

/** Next.js 개발 모드의 HMR 에서도 하나만 유지한다. */
export function getHousingContainer(): HousingContainer {
  const g = globalThis as GlobalWithContainer;
  if (!g[globalKey]) {
    g[globalKey] = createHousingContainer(getCommonContainer());
    void g[globalKey].syncNotices.repairStored();
  }
  return g[globalKey]!;
}
