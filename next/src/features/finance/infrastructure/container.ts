import { getCommonContainer, type CommonContainer } from "@/common/infrastructure/container";
import type { Clock, Logger } from "@/common/application/system";
import type { SchemeRepository } from "../application/ports/scheme-repository";
import type { SchemeSourcePort } from "../application/ports/scheme-source";
import type { SavedSchemeRepository } from "../application/ports/saved-scheme-repository";
import type { SyncRunRepository } from "../application/ports/sync-run-repository";
import { ManageSavedSchemes } from "../application/use-cases/manage-saved-schemes";
import { EvaluateEligibility } from "../application/use-cases/evaluate-eligibility";
import { GetSchemeDetail } from "../application/use-cases/get-scheme-detail";
import { SearchSchemes } from "../application/use-cases/search-schemes";
import { SyncSchemesFromSource } from "../application/use-cases/sync-schemes-from-source";
import { loadFinanceConfig, type FinanceConfig } from "./config";
import { createFinanceRepositories } from "./create-repositories";
import { CuratedSource } from "./sources/curated/curated-source";
import { OntongFinanceSource } from "./sources/ontong/ontong-finance-source";

/** 금융·자금 섹션에 주입되는 유스케이스·저장소 묶음 */
export interface FinanceContainer {
  config: FinanceConfig; // 주거·자금 환경 설정
  clock: Clock; // 현재 시각 포트
  logger: Logger; // 공통 로그 포트
  schemes: SchemeRepository; // 제도 저장소
  savedSchemes: SavedSchemeRepository; // 관심 제도 저장소
  syncRuns: SyncRunRepository; // 수집 실행 저장소
  /** 등록된 모든 소스 (활성 여부와 무관) */
  allSources: SchemeSourcePort[]; // 등록된 모든 소스 (활성 여부와 무관)
  searchSchemes: SearchSchemes; // 제도 검색 유스케이스
  getSchemeDetail: GetSchemeDetail; // 제도 상세 유스케이스
  evaluateEligibility: EvaluateEligibility; // 자격 판정 유스케이스
  manageSavedSchemes: ManageSavedSchemes; // 관심 제도 유스케이스
  syncSchemes: SyncSchemesFromSource; // 제도 수집 유스케이스
}

/** 주거·자금 테스트·로컬 설정 덮어쓰기. */
export interface FinanceOverrides {
  config?: Partial<FinanceConfig>; // 테스트에서 덮어쓸 설정
}

/** 금융·자금 섹션의 의존성 조립 지점. 공통 의존성은 CommonContainer 에서 받는다. */
export function createFinanceContainer(common: CommonContainer, overrides: FinanceOverrides = {}): FinanceContainer {
  const { clock, logger } = common;
  const config = { ...loadFinanceConfig(), ...overrides.config };

  const { schemes, savedSchemes, syncRuns } = createFinanceRepositories(common.persistence);

  const allSources: SchemeSourcePort[] = [
    new CuratedSource(),
    new OntongFinanceSource({ apiKey: config.ontongApiKey, logger }),
  ];
  const active =
    config.enabledSources.length > 0 ? allSources.filter((s) => config.enabledSources.includes(s.id)) : allSources;

  return {
    config,
    clock,
    logger,
    schemes,
    savedSchemes,
    syncRuns,
    allSources,
    searchSchemes: new SearchSchemes(schemes, clock),
    getSchemeDetail: new GetSchemeDetail(schemes, clock),
    evaluateEligibility: new EvaluateEligibility(clock),
    manageSavedSchemes: new ManageSavedSchemes(savedSchemes, schemes, clock),
    syncSchemes: new SyncSchemesFromSource(active, schemes, syncRuns, clock, logger),
  };
}

const globalKey = Symbol.for("everything_about_youth.finance-container"); // HMR 간 싱글톤 키
type GlobalWithContainer = typeof globalThis & { [globalKey]?: FinanceContainer };

/** Next.js 개발 모드의 HMR 에서도 하나만 유지한다. */
export function getFinanceContainer(): FinanceContainer {
  const g = globalThis as GlobalWithContainer;
  if (!g[globalKey]) g[globalKey] = createFinanceContainer(getCommonContainer());
  return g[globalKey]!;
}
