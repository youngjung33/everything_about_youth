import { getSchemeStatus, type FinanceScheme } from "@/features/finance/domain/scheme";
import { evaluateEligibility } from "@/features/finance/domain/eligibility/evaluate";
import type { ApplicantProfile } from "@/features/finance/domain/eligibility/applicant";
import { todayInKst } from "@/common/domain/date";
import type { Clock } from "@/common/application/system";
import type { SchemeRepository } from "../ports/scheme-repository";
import type { SavedSchemeRepository } from "../ports/saved-scheme-repository";
import type { SchemeListItem } from "./search-schemes";

/** 회원 한 명이 저장할 수 있는 관심 상품 수. 남용과 목록 조회 부담을 막는다. */
export const MAX_SAVED_PROGRAMS = 100;

/** 관심 저장 시도 결과 */
export type SaveSchemeResult = { status: "saved" } | { status: "already" } | { status: "not_found" } | { status: "limit"; max: number };

/** 관심 금융·자금 상품 저장·목록·동기화 병합 */
export class ManageSavedSchemes {
  constructor(
    private readonly saved: SavedSchemeRepository,
    private readonly schemes: SchemeRepository,
    private readonly clock: Clock,
  ) {}

  async save(userId: string, schemeId: string): Promise<SaveSchemeResult> {
    if (await this.saved.isSaved(userId, schemeId)) return { status: "already" };
    if (!(await this.schemes.findById(schemeId))) return { status: "not_found" };
    if ((await this.saved.count(userId)) >= MAX_SAVED_PROGRAMS) return { status: "limit", max: MAX_SAVED_PROGRAMS };
    await this.saved.save(userId, schemeId, this.clock.now().toISOString());
    return { status: "saved" };
  }

  async unsave(userId: string, schemeId: string): Promise<void> {
    await this.saved.remove(userId, schemeId);
  }

  async listIds(userId: string): Promise<string[]> {
    return (await this.saved.list(userId)).map((s) => s.schemeId);
  }

  async list(userId: string, profile?: ApplicantProfile): Promise<SchemeListItem[]> {
    const today = todayInKst(this.clock.now());
    const rows = await this.saved.list(userId);
    const found = await this.schemes.findByIds(rows.map((row) => row.schemeId));
    const byId = new Map(found.map((program) => [program.id, program]));
    const items: SchemeListItem[] = [];
    for (const row of rows) {
      const program = byId.get(row.schemeId);
      if (!program) continue;
      items.push(toItem(program, today, profile));
    }
    return items;
  }

  async merge(userId: string, schemeIds: string[]): Promise<string[]> {
    const unique = [...new Set(schemeIds.map((id) => id.trim()).filter(Boolean))];
    if (unique.length === 0) return this.listIds(userId);
    const savedSet = new Set(await this.listIds(userId));
    const found = new Set((await this.schemes.findByIds(unique)).map((p) => p.id));
    let count = await this.saved.count(userId);
    const savedAt = this.clock.now().toISOString();
    for (const id of unique) {
      if (savedSet.has(id) || !found.has(id)) continue;
      if (count >= MAX_SAVED_PROGRAMS) break;
      await this.saved.save(userId, id, savedAt);
      savedSet.add(id);
      count++;
    }
    return this.listIds(userId);
  }
}

function toItem(program: FinanceScheme, today: string, profile?: ApplicantProfile): SchemeListItem {
  return {
    program,
    status: getSchemeStatus(program, today),
    eligibility: profile ? evaluateEligibility(program, profile, today) : null,
  };
}
