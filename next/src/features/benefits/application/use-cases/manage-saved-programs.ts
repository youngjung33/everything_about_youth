import { getProgramStatus, type BenefitProgram } from "@/features/benefits/domain/program";
import { evaluateEligibility } from "@/features/benefits/domain/eligibility/evaluate";
import type { ApplicantProfile } from "@/features/benefits/domain/eligibility/applicant";
import { todayInKst } from "@/common/domain/date";
import type { Clock } from "@/common/application/system";
import type { ProgramRepository } from "../ports/program-repository";
import type { SavedProgramRepository } from "../ports/saved-program-repository";
import type { ProgramListItem } from "./search-programs";

/** 회원 한 명이 저장할 수 있는 관심 정책 수 */
export const MAX_SAVED_PROGRAMS = 100;

/** 저장 시도 결과 */
export type SaveProgramResult = { status: "saved" } | { status: "already" } | { status: "not_found" } | { status: "limit"; max: number };

/** 관심 정책 저장·목록 유스케이스 */
export class ManageSavedPrograms {
  constructor(
    private readonly saved: SavedProgramRepository,
    private readonly programs: ProgramRepository,
    private readonly clock: Clock,
  ) {}

  async save(userId: string, programId: string): Promise<SaveProgramResult> {
    if (await this.saved.isSaved(userId, programId)) return { status: "already" };
    if (!(await this.programs.findById(programId))) return { status: "not_found" };
    if ((await this.saved.count(userId)) >= MAX_SAVED_PROGRAMS) return { status: "limit", max: MAX_SAVED_PROGRAMS };
    await this.saved.save(userId, programId, this.clock.now().toISOString());
    return { status: "saved" };
  }

  async unsave(userId: string, programId: string): Promise<void> {
    await this.saved.remove(userId, programId);
  }

  async listIds(userId: string): Promise<string[]> {
    return (await this.saved.list(userId)).map((s) => s.programId);
  }

  /** 저장 순(최근 우선). 삭제된 정책은 건너뜀. profile 있으면 자격 판정 포함 */
  async list(userId: string, profile?: ApplicantProfile): Promise<ProgramListItem[]> {
    const today = todayInKst(this.clock.now());
    const rows = await this.saved.list(userId);
    const found = await this.programs.findByIds(rows.map((row) => row.programId));
    const byId = new Map(found.map((program) => [program.id, program]));
    const items: ProgramListItem[] = [];
    for (const row of rows) {
      const program = byId.get(row.programId);
      if (!program) continue;
      items.push(toItem(program, today, profile));
    }
    return items;
  }

  async merge(userId: string, programIds: string[]): Promise<string[]> {
    const unique = [...new Set(programIds.map((id) => id.trim()).filter(Boolean))];
    if (unique.length === 0) return this.listIds(userId);
    const savedSet = new Set(await this.listIds(userId));
    const found = new Set((await this.programs.findByIds(unique)).map((p) => p.id));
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

function toItem(program: BenefitProgram, today: string, profile?: ApplicantProfile): ProgramListItem {
  return {
    program,
    status: getProgramStatus(program, today),
    eligibility: profile ? evaluateEligibility(program, profile, today) : null,
  };
}
