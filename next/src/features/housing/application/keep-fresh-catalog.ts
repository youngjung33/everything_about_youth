import type { Logger } from "@/common/application/system";
import { todayInKst } from "@/common/domain/date";
import type { SourceId } from "@/features/housing/domain/enums";
import type { SourceFreshness } from "./ports/sync-run-repository";

/** 카탈로그를 다시 수집할지 판단하는 입력 */
export interface KeepFreshHousingCatalogDeps {
  staleMs: number; // 이보다 오래된 성공 수집은 다시 한다. 재시도 간격의 상한이기도 하다
  retryMs: number; // 실패 뒤 첫 재시도까지의 간격. 실패가 이어지면 두 배씩 늘린다
  sources: SourceId[]; // 최신으로 유지할 소스
  freshness(): Promise<SourceFreshness[]>; // 소스별 수집 이력
  now(): Date; // 현재 시각
  run(sourceIds: SourceId[]): Promise<void>; // 지정한 소스 수집
  logger: Logger; // 로거
}

/** 최신 유지 실행 결과. waiting 은 실패한 소스의 재시도 간격을 기다리는 중이라는 뜻이다. */
export type KeepFreshResult = "fresh" | "waiting" | "ran" | "busy" | "failed";

/** 소스별로 오래된 임대주택 카탈로그만 다시 수집한다. */
export class KeepFreshHousingCatalog {
  private running = false;
  private crash: { at: number; count: number } | null = null; // 이력에 남지 않은 예외

  constructor(private readonly deps: KeepFreshHousingCatalogDeps) {}

  /** 수집이 필요한 소스만 실행한다. 실패해도 호출 쪽은 막지 않는다. */
  async execute(): Promise<KeepFreshResult> {
    if (this.running) return "busy";
    this.running = true;
    try {
      const now = this.deps.now().getTime();
      if (this.crash && now - this.crash.at < this.retryDelay(this.crash.count)) return "waiting";
      const rows = new Map((await this.deps.freshness()).map((row) => [row.source, row]));
      const stale = this.deps.sources.filter((source) => !this.isFresh(rows.get(source), now));
      if (stale.length === 0) return "fresh";
      const due = stale.filter((source) => !this.isWaiting(rows.get(source), now));
      if (due.length === 0) return "waiting";
      await this.deps.run(due);
      this.crash = null;
      return "ran";
    } catch (error) {
      this.crash = { at: this.deps.now().getTime(), count: (this.crash?.count ?? 0) + 1 };
      this.deps.logger.error("[housing] 카탈로그를 다시 수집하지 못했습니다.", { error });
      return "failed";
    } finally {
      this.running = false;
    }
  }

  /** 목록·상세 요청을 막지 않고 뒤에서 수집한다. */
  kick(): void {
    void this.execute();
  }

  private isFresh(row: SourceFreshness | undefined, now: number): boolean {
    if (!row?.lastSuccessAt) return false;
    const last = new Date(row.lastSuccessAt);
    return todayInKst(last) === todayInKst(new Date(now)) && now - last.getTime() < this.deps.staleMs;
  }

  private isWaiting(row: SourceFreshness | undefined, now: number): boolean {
    if (!row || row.failures === 0) return false;
    return now - Date.parse(row.lastAttemptAt) < this.retryDelay(row.failures);
  }

  private retryDelay(failures: number): number {
    return Math.min(this.deps.staleMs, this.deps.retryMs * 2 ** (failures - 1));
  }
}
