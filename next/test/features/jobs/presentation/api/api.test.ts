import { describe, expect, it } from "vitest";
import type { Clock } from "@/common/application/system";
import { SearchJobPostings } from "@/features/jobs/application/use-cases/search-job-postings";
import type { JobPostingRepository, PostingSearchQuery } from "@/features/jobs/application/ports/posting-repository";
import { createJobPosting } from "@/features/jobs/domain/identity";
import type { JobPosting, JobPostingDraft } from "@/features/jobs/domain/job-posting";
import { GetJobPostingDetail } from "@/features/jobs/application/use-cases/get-job-posting-detail";
import { ManageSavedJobPostings, MAX_SAVED_PROGRAMS } from "@/features/jobs/application/use-cases/manage-saved-postings";
import type { SavedPosting, SavedJobPostingRepository } from "@/features/jobs/application/ports/saved-posting-repository";
import {
  handleGetMeta,
  handleGetPosting,
  handleListPostings,
  handlePostingCalendar,
  handleSavePosting,
  type JobsApiDeps,
} from "@/features/jobs/presentation/api/handlers";

const clock: Clock = { now: () => new Date("2026-10-12T03:00:00Z") };

const draft = (over: Partial<JobPostingDraft> = {}): JobPostingDraft => ({
  title: "서울 청년 월세",
  organization: "서울시",
  hireTypeId: "youth",
  tags: ["월세"],
  regions: [{ sido: "서울", sigungu: "마포구" }],
  applicationStart: "2026-10-01",
  applicationEnd: "2026-10-15",
  announcementDate: "2026-09-28",
  summary: "요약",
  url: "https://example.com/p1",
  sources: [{ source: "demo", externalId: "1", url: null, raw: {}, fetchedAt: "2026-10-11T00:00:00.000Z" }],
  ...over,
});

class MemorySaved implements SavedJobPostingRepository {
  rows: SavedPosting[] = [];
  async list() {
    return [...this.rows];
  }
  async isSaved(_userId: string, postingId: string) {
    return this.rows.some((r) => r.postingId === postingId);
  }
  async count() {
    return this.rows.length;
  }
  async save(_userId: string, postingId: string, savedAt: string) {
    if (!this.rows.some((r) => r.postingId === postingId)) this.rows.push({ postingId, savedAt });
  }
  async remove(_userId: string, postingId: string) {
    this.rows = this.rows.filter((r) => r.postingId !== postingId);
  }
}

class FakeRepo implements JobPostingRepository {
  constructor(private readonly store: JobPosting[]) {}
  async search(query: PostingSearchQuery) {
    const items = query.limit !== undefined ? this.store.slice(query.offset ?? 0, (query.offset ?? 0) + query.limit) : this.store;
    return { items, total: this.store.length };
  }
  async findById(id: string) {
    return this.store.find((p) => p.id === id) ?? null;
  }
  async findByIds(ids: string[]) {
    const out = [];
    for (const id of ids) {
      const item = await this.findById(id);
      if (item) out.push(item);
    }
    return out;
  }
  async findExistingFor() {
    return [];
  }
  async upsertMany() {
    return { inserted: 0, updated: 0 };
  }
}

function setup(drafts: JobPostingDraft[]) {
  const postings = drafts.map(createJobPosting);
  const repo = new FakeRepo(postings);
  const saved = new MemorySaved();
  const deps: JobsApiDeps = {
    searchPostings: new SearchJobPostings(repo, clock),
    getJobPostingDetail: new GetJobPostingDetail(repo, clock),
    manageSavedPostings: new ManageSavedJobPostings(saved, repo, clock),
    syncRuns: { lastSuccessAt: async () => null },
    clock,
  };
  return { deps, postings, saved };
}

describe("jobs API handlers", () => {
  it("없는 id 는 POSTING_NOT_FOUND", async () => {
    const { deps } = setup([draft()]);
    await expect(handleGetPosting("missing", new URLSearchParams(), deps)).rejects.toMatchObject({ code: "POSTING_NOT_FOUND" });
  });

  it("관심 저장 not_found", async () => {
    const { deps } = setup([]);
    await expect(handleSavePosting("u1", "nope", deps)).rejects.toMatchObject({ code: "POSTING_NOT_FOUND" });
  });

  it("마감일 없으면 BAD_REQUEST", async () => {
    const { deps, postings } = setup([draft({ applicationEnd: null })]);
    await expect(handlePostingCalendar(postings[0]!.id, deps)).rejects.toMatchObject({ code: "BAD_REQUEST" });
  });

  it("관심 상한이면 BAD_REQUEST", async () => {
    const { deps, postings, saved } = setup([draft()]);
    saved.rows = Array.from({ length: MAX_SAVED_PROGRAMS }, (_, i) => ({
      postingId: `full${i}`,
      savedAt: "2026-10-01T00:00:00.000Z",
    }));
    await expect(handleSavePosting("u1", postings[0]!.id, deps)).rejects.toMatchObject({ code: "BAD_REQUEST" });
  });

  it("pageSize 는 API 상한(50)으로 clamp", async () => {
    const { deps } = setup([draft()]);
    const list = await handleListPostings(new URLSearchParams({ pageSize: "999" }), deps);
    expect(list.body.pageSize).toBe(50);
  });

  it("목록·상세·meta", async () => {
    const { deps, postings } = setup([draft()]);
    const list = await handleListPostings(new URLSearchParams(), deps);
    expect(list.body.items).toHaveLength(1);
    expect(list.body.items[0]!.id).toBe(postings[0]!.id);

    const detail = await handleGetPosting(postings[0]!.id, new URLSearchParams(), deps);
    expect(detail.body.title).toBe("서울 청년 월세");

    const meta = await handleGetMeta(deps);
    expect(meta.body.categories.length).toBeGreaterThan(0);
  });

  it("목록 조건 필터를 저장소로 넘기고 조건 라벨을 함께 내린다", async () => {
    const postings = [createJobPosting(draft({ careerLevel: "any", educationLevel: "high_school", payLabel: "월급 250만원" }))];
    const seen: PostingSearchQuery[] = [];
    const repo = new FakeRepo(postings);
    const search = repo.search.bind(repo);
    repo.search = async (query) => {
      seen.push(query);
      return search(query);
    };
    const { deps } = setup([]);
    deps.searchPostings = new SearchJobPostings(repo, clock);

    const list = await handleListPostings(new URLSearchParams("career=newcomer&career=any&edu=any"), deps);
    expect(seen[0]).toMatchObject({ careerLevels: ["newcomer", "any"], educationLevels: ["any"] });
    expect(list.body.items[0]).toMatchObject({
      careerLevel: "any",
      careerLabel: "경력 무관",
      educationLevel: "high_school",
      educationLabel: "고졸 이상",
      payLabel: "월급 250만원",
    });
    const meta = await handleGetMeta(deps);
    expect(meta.body.careers.map((o) => o.value)).toEqual(["newcomer", "experienced", "any"]);
  });

  it("캘린더 ICS", async () => {
    const { deps, postings } = setup([draft()]);
    const res = await handlePostingCalendar(postings[0]!.id, deps);
    expect(res.headers.get("Content-Type")).toContain("text/calendar");
  });
});
