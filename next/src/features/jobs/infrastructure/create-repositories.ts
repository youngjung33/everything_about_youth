import type { JobPostingRepository } from "../application/ports/posting-repository";
import type { SavedJobPostingRepository } from "../application/ports/saved-posting-repository";
import type { SyncRunRepository } from "../application/ports/sync-run-repository";
import { type AppPersistence, requireSqlite } from "@/common/infrastructure/persistence/create-persistence";
import { SqliteJobPostingRepository } from "./persistence/sqlite/sqlite-posting-repository";
import { SqliteSavedJobPostingRepository } from "./persistence/sqlite/sqlite-saved-posting-repository";
import { SqliteSyncRunRepository } from "./persistence/sqlite/sqlite-sync-run-repository";

/** 일자리 SQLite 리포지토리. 2차 Postgres 는 이 함수만 jobs 쪽에서 분기한다. */
export function createJobsRepositories(persistence: AppPersistence): {
  postings: JobPostingRepository; // 채용 공고 저장소
  savedPostings: SavedJobPostingRepository; // 관심 공고 저장소
  syncRuns: SyncRunRepository; // 수집 실행 이력 저장소
} {
  const db = requireSqlite(persistence).db;
  return {
    postings: new SqliteJobPostingRepository(db),
    savedPostings: new SqliteSavedJobPostingRepository(db),
    syncRuns: new SqliteSyncRunRepository(db),
  };
}
