import type { Logger } from "@/common/application/system";
import { todayInKst } from "@/common/domain/date";

/** 카탈로그를 다시 수집할지 판단하는 입력 */
export interface KeepFreshHousingCatalogDeps {
  staleMs: number; // 이보다 오래된 성공 수집은 다시 한다
  lastSuccessAt(): Promise<string | null>; // 마지막 성공 수집 시각
  now(): Date; // 현재 시각
  run(): Promise<void>; // 실제 수집
  logger: Logger; // 로거
}

/** 임대주택 카탈로그가 오래되면 다시 수집한다. */
export class KeepFreshHousingCatalog {
  private running = false;

  constructor(private readonly deps: KeepFreshHousingCatalogDeps) {}

  /** 수집이 필요하면 실행하고, 이미 최신이면 건너뛴다. 실패해도 호출 쪽은 막지 않는다. */
  async execute(): Promise<"fresh" | "ran" | "busy" | "failed"> {
    if (this.running) return "busy";
    this.running = true;
    try {
      const now = this.deps.now();
      let lastIso: string | null = null;
      try {
        lastIso = await this.deps.lastSuccessAt();
      } catch (error) {
        this.deps.logger.warn("[housing] 마지막 수집 시각을 읽지 못해 다시 수집합니다.", { error });
      }
      if (lastIso) {
        const last = new Date(lastIso);
        const sameDay = todayInKst(last) === todayInKst(now);
        if (sameDay && now.getTime() - last.getTime() < this.deps.staleMs) return "fresh";
      }
      await this.deps.run();
      return "ran";
    } catch (error) {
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
}
