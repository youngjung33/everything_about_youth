import { getJobPostingStatus, type JobPosting } from "@/features/jobs/domain/job-posting";
import { evaluateEligibility } from "@/features/jobs/domain/eligibility/evaluate";
import type { ApplicantProfile } from "@/features/jobs/domain/eligibility/applicant";
import { todayInKst } from "@/common/domain/date";
import type { Clock } from "@/common/application/system";
import type { JobPostingRepository } from "../ports/posting-repository";
import type { SavedJobPostingRepository } from "../ports/saved-posting-repository";
import type { PostingListItem } from "./search-job-postings";

/** 회원 한 명이 저장할 수 있는 관심 채용 수. 남용과 목록 조회 부담을 막는다. */
export const MAX_SAVED_POSTINGS = 100;

/** 저장 시도 결과 */
export type SavePostingResult =
  | { status: "saved" }
  | { status: "already" }
  | { status: "not_found" }
  | { status: "limit"; max: number };

/** @deprecated 이름 호환 — `ManageSavedJobPostings` 사용 */
export type ManageSavedPostings = ManageSavedJobPostings;

/** @deprecated `MAX_SAVED_POSTINGS` 사용 */
export const MAX_SAVED_PROGRAMS = MAX_SAVED_POSTINGS;

/** @deprecated `SavePostingResult` 사용 */
export type SaveSchemeResult = SavePostingResult;

/** 저장 채용 공고 관리 */
export class ManageSavedJobPostings {
  constructor(
    private readonly saved: SavedJobPostingRepository,
    private readonly postings: JobPostingRepository,
    private readonly clock: Clock,
  ) {}

  async save(userId: string, postingId: string): Promise<SavePostingResult> {
    if (await this.saved.isSaved(userId, postingId)) return { status: "already" };
    if (!(await this.postings.findById(postingId))) return { status: "not_found" };
    if ((await this.saved.count(userId)) >= MAX_SAVED_POSTINGS) return { status: "limit", max: MAX_SAVED_POSTINGS };
    await this.saved.save(userId, postingId, this.clock.now().toISOString());
    return { status: "saved" };
  }

  async unsave(userId: string, postingId: string): Promise<void> {
    await this.saved.remove(userId, postingId);
  }

  async listIds(userId: string): Promise<string[]> {
    return (await this.saved.list(userId)).map((s) => s.postingId);
  }

  async list(userId: string, profile?: ApplicantProfile): Promise<PostingListItem[]> {
    const today = todayInKst(this.clock.now());
    const rows = await this.saved.list(userId);
    const found = await this.postings.findByIds(rows.map((row) => row.postingId));
    const byId = new Map(found.map((program) => [program.id, program]));
    const items: PostingListItem[] = [];
    for (const row of rows) {
      const program = byId.get(row.postingId);
      if (!program) continue;
      items.push(toItem(program, today, profile));
    }
    return items;
  }

  async merge(userId: string, postingIds: string[]): Promise<string[]> {
    const unique = [...new Set(postingIds.map((id) => id.trim()).filter(Boolean))];
    if (unique.length === 0) return this.listIds(userId);
    const savedSet = new Set(await this.listIds(userId));
    const found = new Set((await this.postings.findByIds(unique)).map((p) => p.id));
    let count = await this.saved.count(userId);
    const savedAt = this.clock.now().toISOString();
    for (const id of unique) {
      if (savedSet.has(id) || !found.has(id)) continue;
      if (count >= MAX_SAVED_POSTINGS) break;
      await this.saved.save(userId, id, savedAt);
      savedSet.add(id);
      count++;
    }
    return this.listIds(userId);
  }
}

function toItem(program: JobPosting, today: string, profile?: ApplicantProfile): PostingListItem {
  return {
    program,
    status: getJobPostingStatus(program, today),
    eligibility: profile ? evaluateEligibility(program, profile, today) : null,
  };
}
