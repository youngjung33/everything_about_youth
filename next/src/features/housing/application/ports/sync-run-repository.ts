import type { SourceId } from "@/features/housing/domain/enums";

/** 수집 실행 상태 */
export type SyncRunStatus = "running" | "success" | "failed" | "skipped";

/** 수집 실행 이력 한 건 */
export interface SyncRun {
  id: number; // 수집 실행 행 id
  source: SourceId; // 데이터 소스
  status: SyncRunStatus; // 수집 결과 상태
  startedAt: string; // 시작 시각(ISO)
  finishedAt: string | null; // 종료 시각(ISO)
  fetchedCount: number; // 가져온 건수
  insertedCount: number; // 삽입 건수
  updatedCount: number; // 갱신 건수
  error: string | null; // 오류 메시지
}

/** 실행 종료 시 기록할 통계·오류 */
export interface SyncRunFinish {
  status: Exclude<SyncRunStatus, "running">; // 수집 종료 상태
  finishedAt: string; // 종료 시각(ISO)
  fetchedCount: number; // 가져온 건수
  insertedCount: number; // 삽입 건수
  updatedCount: number; // 갱신 건수
  error?: string | null; // 오류 메시지
}

/** 소스 하나가 얼마나 최신인지 */
export interface SourceFreshness {
  source: SourceId; // 데이터 소스
  lastSuccessAt: string | null; // 마지막 성공 수집이 끝난 시각(ISO)
  lastAttemptAt: string; // 마지막 시도가 끝난 시각(ISO). 끝나지 않았으면 시작 시각
  failures: number; // 마지막 성공 뒤에 성공하지 못한 시도 수(실패·건너뜀·미완료)
}

/** 수집 실행 이력 저장소 포트 */
export interface SyncRunRepository {
  start(source: SourceId, startedAt: string): Promise<number>; // 수집 실행 시작
  finish(id: number, result: SyncRunFinish): Promise<void>; // 수집 실행 종료 기록
  listRecent(limit: number): Promise<SyncRun[]>; // 최근 실행 이력
  /** 소스별 가장 최근 실행 */
  latestPerSource(): Promise<SyncRun[]>; // 소스별 가장 최근 실행
  /** 소스별 마지막 성공과 그 뒤의 실패 수. 수집한 적 없는 소스는 빠진다. */
  freshnessPerSource(): Promise<SourceFreshness[]>; // 소스별 최신 여부 판단용 이력
  /** 어느 소스든 마지막으로 성공한 수집이 끝난 시각(ISO). 한 번도 성공한 적이 없으면 null. 공고 데이터가 마지막으로 갱신된 시각으로 쓴다. */
  lastSuccessAt(): Promise<string | null>; // 어느 소스든 마지막으로 성공한 수집이 끝난 시각(ISO). 한 번도 성공한 적이 없으면 null. 공고 데이터가 마지막으로 갱신된 시각으로 쓴다
}

