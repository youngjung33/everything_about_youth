import { getCommonContainer, type CommonContainer } from "@/common/infrastructure/container";
import type { Clock, Logger } from "@/common/application/system";
import type { ProgramRepository } from "../application/ports/program-repository";
import type { ProgramSourcePort } from "../application/ports/program-source";
import type { SavedProgramRepository } from "../application/ports/saved-program-repository";
import type { SyncRunRepository } from "../application/ports/sync-run-repository";
import { ManageSavedPrograms } from "../application/use-cases/manage-saved-programs";
import { EvaluateEligibility } from "../application/use-cases/evaluate-eligibility";
import { GetProgramDetail } from "../application/use-cases/get-program-detail";
import { SearchPrograms } from "../application/use-cases/search-programs";
import { SyncProgramsFromSource } from "../application/use-cases/sync-programs-from-source";
import { loadBenefitsConfig, type BenefitsConfig } from "./config";
import { createBenefitsRepositories } from "./create-repositories";
import { CuratedSource } from "./sources/curated/curated-source";
import { OntongSource } from "./sources/ontong/ontong-source";

/** 청년 혜택 섹션 의존성 묶음 */
export interface BenefitsContainer {
  config: BenefitsConfig; // 청년 혜택 환경 설정
  clock: Clock; // 현재 시각 포트
  logger: Logger; // 공통 로그 포트
  programs: ProgramRepository; // 정책 저장소
  savedPrograms: SavedProgramRepository; // 관심 정책 저장소
  syncRuns: SyncRunRepository; // 수집 실행 저장소
  /** 등록된 모든 소스 (활성 여부 무관) */
  allSources: ProgramSourcePort[]; // 등록된 모든 소스 (활성 여부 무관)
  searchPrograms: SearchPrograms; // 정책 검색 유스케이스
  getProgramDetail: GetProgramDetail; // 정책 상세 유스케이스
  evaluateEligibility: EvaluateEligibility; // 자격 판정 유스케이스
  manageSavedPrograms: ManageSavedPrograms; // 관심 정책 유스케이스
  syncPrograms: SyncProgramsFromSource; // 정책 수집 유스케이스
}

/** 테스트·로컬용 설정 덮어쓰기 */
export interface BenefitsOverrides {
  config?: Partial<BenefitsConfig>; // 테스트에서 덮어쓸 설정
}

/** 청년 혜택 의존성 조립. 공통 의존성은 CommonContainer 에서 받는다. */
export function createBenefitsContainer(common: CommonContainer, overrides: BenefitsOverrides = {}): BenefitsContainer {
  const { clock, logger } = common;
  const config = { ...loadBenefitsConfig(), ...overrides.config };

  const { programs, savedPrograms, syncRuns } = createBenefitsRepositories(common.persistence);

  const ontong = new OntongSource({ apiKey: config.ontongApiKey, logger });
  const ontongAvailable = ontong.checkAvailability().available;
  const allSources: ProgramSourcePort[] = [ontong, new CuratedSource({ ontongAvailable })];
  // 키 없이 ontong 만 켜 둔 설정에서도 대체 목록이 채워지게 한다.
  const fallback = !ontongAvailable && config.enabledSources.includes("ontong");
  const active =
    config.enabledSources.length > 0
      ? allSources.filter((s) => config.enabledSources.includes(s.id) || (fallback && s.id === "curated"))
      : allSources;

  return {
    config,
    clock,
    logger,
    programs,
    savedPrograms,
    syncRuns,
    allSources,
    searchPrograms: new SearchPrograms(programs, clock),
    getProgramDetail: new GetProgramDetail(programs, clock),
    evaluateEligibility: new EvaluateEligibility(clock),
    manageSavedPrograms: new ManageSavedPrograms(savedPrograms, programs, clock),
    syncPrograms: new SyncProgramsFromSource(active, programs, syncRuns, clock, logger),
  };
}

const globalKey = Symbol.for("everything_about_youth.benefits-container");
type GlobalWithContainer = typeof globalThis & { [globalKey]?: BenefitsContainer };

/** Next.js HMR 에서도 싱글톤 유지 */
export function getBenefitsContainer(): BenefitsContainer {
  const g = globalThis as GlobalWithContainer;
  if (!g[globalKey]) g[globalKey] = createBenefitsContainer(getCommonContainer());
  return g[globalKey]!;
}
