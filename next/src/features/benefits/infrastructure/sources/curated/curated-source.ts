import type { ProgramSourcePort, SourceAvailability, SourceContext } from "@/features/benefits/application/ports/program-source";
import { curatedDrafts } from "./catalog";

/** 온통청년 키가 없을 때만 쓰는 대체 정책 목록 */
export class CuratedSource implements ProgramSourcePort {
  readonly id = "curated" as const;
  readonly label = "큐레이션 catalog";

  constructor(private readonly options: { ontongAvailable: boolean }) {}

  checkAvailability(): SourceAvailability {
    return this.options.ontongAvailable
      ? { available: false, reason: "온통청년 키가 있어 큐레이션 대체 목록을 쓰지 않습니다." }
      : { available: true };
  }

  async fetchPrograms(ctx: SourceContext) {
    return curatedDrafts(ctx.fetchedAt);
  }
}
