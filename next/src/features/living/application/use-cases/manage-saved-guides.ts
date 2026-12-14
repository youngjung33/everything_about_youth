import { evaluateEligibility } from "@/features/living/domain/eligibility/evaluate";
import type { ApplicantProfile } from "@/features/living/domain/eligibility/applicant";
import { getGuideStatus, type LivingGuide } from "@/features/living/domain/guide";
import { todayInKst } from "@/common/domain/date";
import type { Clock } from "@/common/application/system";
import type { GuideRepository } from "../ports/guide-repository";
import type { SavedGuideRepository } from "../ports/saved-guide-repository";
import type { GuideListItem } from "./search-guides";

/** 회원 한 명이 저장할 수 있는 관심 안내 수. 남용과 목록 조회 부담을 막는다. */
export const MAX_SAVED_GUIDES = 100;

/** 관심 저장 시도 결과 */
export type SaveGuideResult = { status: "saved" } | { status: "already" } | { status: "not_found" } | { status: "limit"; max: number };

/** 관심 생활·행정 안내 저장·목록·동기화 병합 */
export class ManageSavedGuides {
  constructor(
    private readonly saved: SavedGuideRepository,
    private readonly guides: GuideRepository,
    private readonly clock: Clock,
  ) {}

  async save(userId: string, guideId: string): Promise<SaveGuideResult> {
    if (await this.saved.isSaved(userId, guideId)) return { status: "already" };
    if (!(await this.guides.findById(guideId))) return { status: "not_found" };
    if ((await this.saved.count(userId)) >= MAX_SAVED_GUIDES) return { status: "limit", max: MAX_SAVED_GUIDES };
    await this.saved.save(userId, guideId, this.clock.now().toISOString());
    return { status: "saved" };
  }

  async unsave(userId: string, guideId: string): Promise<void> {
    await this.saved.remove(userId, guideId);
  }

  async listIds(userId: string): Promise<string[]> {
    return (await this.saved.list(userId)).map((s) => s.guideId);
  }

  async list(userId: string, profile?: ApplicantProfile): Promise<GuideListItem[]> {
    const today = todayInKst(this.clock.now());
    const rows = await this.saved.list(userId);
    const found = await this.guides.findByIds(rows.map((row) => row.guideId));
    const byId = new Map(found.map((program) => [program.id, program]));
    const items: GuideListItem[] = [];
    for (const row of rows) {
      const program = byId.get(row.guideId);
      if (!program) continue;
      items.push(toItem(program, today, profile));
    }
    return items;
  }

  async merge(userId: string, guideIds: string[]): Promise<string[]> {
    const unique = [...new Set(guideIds.map((id) => id.trim()).filter(Boolean))];
    if (unique.length === 0) return this.listIds(userId);
    const savedSet = new Set(await this.listIds(userId));
    const found = new Set((await this.guides.findByIds(unique)).map((p) => p.id));
    let count = await this.saved.count(userId);
    const savedAt = this.clock.now().toISOString();
    for (const id of unique) {
      if (savedSet.has(id) || !found.has(id)) continue;
      if (count >= MAX_SAVED_GUIDES) break;
      await this.saved.save(userId, id, savedAt);
      savedSet.add(id);
      count++;
    }
    return this.listIds(userId);
  }
}

function toItem(program: LivingGuide, today: string, profile?: ApplicantProfile): GuideListItem {
  return {
    program,
    status: getGuideStatus(program, today),
    eligibility: profile ? evaluateEligibility(program, profile, today) : null,
  };
}