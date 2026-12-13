import { getCommonContainer, type CommonContainer } from "@/common/infrastructure/container";
import type { Clock, Logger } from "@/common/application/system";
import type { GuideRepository } from "../application/ports/guide-repository";
import type { GuideSourcePort } from "../application/ports/guide-source";
import type { SavedGuideRepository } from "../application/ports/saved-guide-repository";
import type { SyncRunRepository } from "../application/ports/sync-run-repository";
import { ManageSavedGuides } from "../application/use-cases/manage-saved-guides";
import { GetGuideDetail } from "../application/use-cases/get-guide-detail";
import { SearchGuides } from "../application/use-cases/search-guides";
import { SyncGuidesFromSource } from "../application/use-cases/sync-guides-from-source";
import { loadLivingConfig, type LivingConfig } from "./config";
import { createLivingRepositories } from "./create-repositories";
import { CuratedSource } from "./sources/curated/curated-source";

/** 생활정보 섹션에 주입되는 유스케이스·저장소 묶음 */
export interface LivingContainer {
  config: LivingConfig; // 이사·생활 환경 설정
  clock: Clock; // 현재 시각 포트
  logger: Logger; // 공통 로그 포트
  guides: GuideRepository; // 안내 저장소
  savedGuides: SavedGuideRepository; // 관심 안내 저장소
  syncRuns: SyncRunRepository; // 수집 실행 저장소
  /** 등록된 모든 소스 (활성 여부와 무관) */
  allSources: GuideSourcePort[]; // 등록된 모든 소스 (활성 여부와 무관)
  searchGuides: SearchGuides; // 안내 검색 유스케이스
  getGuideDetail: GetGuideDetail; // 안내 상세 유스케이스
  manageSavedGuides: ManageSavedGuides; // 관심 안내 유스케이스
  syncGuides: SyncGuidesFromSource; // 안내 수집 유스케이스
}

/** 이사·생활 테스트·로컬 설정 덮어쓰기. */
export interface LivingOverrides {
  config?: Partial<LivingConfig>; // 테스트에서 덮어쓸 설정
}

/** 생활정보 섹션의 의존성 조립 지점. 공통 의존성은 CommonContainer 에서 받는다. */
export function createLivingContainer(common: CommonContainer, overrides: LivingOverrides = {}): LivingContainer {
  const { clock, logger } = common;
  const config = { ...loadLivingConfig(), ...overrides.config };

  const { guides, savedGuides, syncRuns } = createLivingRepositories(common.persistence);

  const allSources: GuideSourcePort[] = [new CuratedSource()];
  const active =
    config.enabledSources.length > 0 ? allSources.filter((s) => config.enabledSources.includes(s.id)) : allSources;

  return {
    config,
    clock,
    logger,
    guides,
    savedGuides,
    syncRuns,
    allSources,
    searchGuides: new SearchGuides(guides, clock),
    getGuideDetail: new GetGuideDetail(guides, clock),
    manageSavedGuides: new ManageSavedGuides(savedGuides, guides, clock),
    syncGuides: new SyncGuidesFromSource(active, guides, syncRuns, clock, logger),
  };
}

const globalKey = Symbol.for("everything_about_youth.living-container"); // HMR 간 싱글톤 키
type GlobalWithContainer = typeof globalThis & { [globalKey]?: LivingContainer };

/** Next.js 개발 모드의 HMR 에서도 하나만 유지한다. */
export function getLivingContainer(): LivingContainer {
  const g = globalThis as GlobalWithContainer;
  if (!g[globalKey]) g[globalKey] = createLivingContainer(getCommonContainer());
  return g[globalKey]!;
}
