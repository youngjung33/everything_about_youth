import type { AppPolicy } from "@/common/application/app-policy";
import type { RuntimeEnv } from "@/common/application/runtime-env";
import { consoleLogger, systemClock, type Clock, type Logger } from "@/common/application/system";
import { loadAppPolicy } from "./config/app-policy-config";
import { loadConfig, type AppConfig } from "./config/env";
import { getRuntimeEnv } from "./config/runtime-env-config";
import { createPersistence, requireSqlite, type AppPersistence } from "./persistence/create-persistence";
import type { SqliteConnection } from "./persistence/sqlite/client";

/**
 * 모든 섹션이 공유하는 의존성(설정, 시계, 로거, DB 연결).
 * 각 섹션(features/*)의 container 가 이것을 받아 자기 리포지토리/유스케이스를 조립한다.
 *
 * 2차: `persistence.driver === "supabase"` 일 때 Postgres 는 각 섹션 `infrastructure/create-repositories.ts` 등에서 선택한다.
 */
export interface CommonContainer {
  config: AppConfig; // 앱 전체 환경 설정
  clock: Clock; // 현재 시각 포트
  logger: Logger; // 공통 로그 포트
  persistence: AppPersistence; // 저장소 묶음
  runtimeEnv: RuntimeEnv; // 배포 환경 이름
  appPolicy: AppPolicy; // 앱 버전 정책
  pingDatabase(): boolean; // DB 가 응답하면 true
  close(): void; // DB 연결을 닫는다
}

/** DI 컨테이너 테스트용 override. */
export interface CommonOverrides {
  config?: Partial<AppConfig>; // 테스트에서 덮어쓸 설정
  logger?: Logger; // 테스트 로거
  clock?: Clock; // 테스트 시계
  persistence?: AppPersistence; // 저장소 묶음
  runtimeEnv?: RuntimeEnv; // 테스트 실행 환경
  appPolicy?: AppPolicy; // 테스트 앱 정책
}

function pingSqlite(persistence: AppPersistence): boolean {
  try {
    requireSqlite(persistence).raw.prepare("SELECT 1").get();
    return true;
  } catch {
    return false;
  }
}

/** 공통 인프라(root) 컨테이너 조립. */
export function createCommonContainer(overrides: CommonOverrides = {}): CommonContainer {
  const config = { ...loadConfig(), ...overrides.config };
  const logger = overrides.logger ?? consoleLogger;
  const clock = overrides.clock ?? systemClock;
  const persistence = overrides.persistence ?? createPersistence(config);
  const runtimeEnv = overrides.runtimeEnv ?? getRuntimeEnv();
  const appPolicy = overrides.appPolicy ?? loadAppPolicy();

  return {
    config,
    clock,
    logger,
    persistence,
    runtimeEnv,
    appPolicy,
    pingDatabase: () => pingSqlite(persistence),
    close: () => {
      if (persistence.driver === "sqlite") persistence.sqlite.close();
    },
  };
}

/** 1차 SQLite 전용. 2차 Postgres 경로에서는 호출하지 않는다. */
export function sqliteOf(common: CommonContainer): SqliteConnection {
  return requireSqlite(common.persistence);
}

const globalKey = Symbol.for("everything_about_youth.common-container");
type GlobalWithContainer = typeof globalThis & { [globalKey]?: CommonContainer };

/** Next.js 개발 모드의 HMR 에서도 DB 연결을 하나만 유지한다. */
export function getCommonContainer(): CommonContainer {
  const g = globalThis as GlobalWithContainer;
  if (!g[globalKey]) g[globalKey] = createCommonContainer();
  return g[globalKey]!;
}
