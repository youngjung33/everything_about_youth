import { index, integer, primaryKey, sqliteTable, text } from "drizzle-orm/sqlite-core";
import { users } from "@/common/infrastructure/persistence/sqlite/schema";

/**
 * 개념 모델은 Postgres(Supabase)로 그대로 옮길 수 있도록 설계:
 *  - ID는 문자열, 날짜는 'YYYY-MM-DD' 텍스트, 시각은 ISO 텍스트
 *  - 배열/JSON 컬럼 대신 조인 테이블 사용
 *  - 관심 공고(saved_job_postings)만 회원(user_id)에 묶인다. 비회원은 앱 기기에만 둔다.
 */
export const jobPostings = sqliteTable(
  "job_postings",
  {
    id: text("id").primaryKey(),
    mergeKey: text("merge_key").notNull(),
    title: text("title").notNull(),
    organization: text("organization").notNull(),
    hireTypeId: text("hire_type_id").notNull(),
    applicationStart: text("application_start"),
    applicationEnd: text("application_end"),
    announcementDate: text("announcement_date"),
    summary: text("summary"),
    url: text("url"),
    careerLevel: text("career_level"),
    educationLevel: text("education_level"),
    payLabel: text("pay_label"),
    createdAt: text("created_at").notNull(),
    updatedAt: text("updated_at").notNull(),
  },
  (t) => [
    index("job_postings_merge_key_idx").on(t.mergeKey),
    index("job_postings_career_level_idx").on(t.careerLevel),
    index("job_postings_hire_type_idx").on(t.hireTypeId),
    index("job_postings_application_end_idx").on(t.applicationEnd),
  ],
);

/** jobPostingRegions */
export const jobPostingRegions = sqliteTable(
  "job_posting_regions",
  {
    postingId: text("posting_id")
      .notNull()
      .references(() => jobPostings.id, { onDelete: "cascade" }),
    sido: text("sido").notNull(),
    sigungu: text("sigungu").notNull().default(""),
  },
  (t) => [primaryKey({ columns: [t.postingId, t.sido, t.sigungu] }), index("job_posting_regions_sido_idx").on(t.sido, t.sigungu)],
);

/** jobPostingTags */
export const jobPostingTags = sqliteTable(
  "job_posting_tags",
  {
    postingId: text("posting_id")
      .notNull()
      .references(() => jobPostings.id, { onDelete: "cascade" }),
    tag: text("tag").notNull(),
  },
  (t) => [primaryKey({ columns: [t.postingId, t.tag] }), index("job_posting_tags_tag_idx").on(t.tag)],
);

/** jobPostingSources */
export const jobPostingSources = sqliteTable(
  "job_posting_sources",
  {
    source: text("source").notNull(),
    externalId: text("external_id").notNull(),
    postingId: text("posting_id")
      .notNull()
      .references(() => jobPostings.id, { onDelete: "cascade" }),
    url: text("url"),
    rawPayload: text("raw_payload"),
    fetchedAt: text("fetched_at").notNull(),
  },
  (t) => [primaryKey({ columns: [t.source, t.externalId] }), index("job_posting_sources_posting_idx").on(t.postingId)],
);

/** savedJobPostings */
export const savedJobPostings = sqliteTable(
  "saved_job_postings",
  {
    userId: text("user_id")
      .notNull()
      .references(() => users.id, { onDelete: "cascade" }),
    postingId: text("posting_id")
      .notNull()
      .references(() => jobPostings.id, { onDelete: "cascade" }),
    createdAt: text("created_at").notNull(),
  },
  (t) => [primaryKey({ columns: [t.userId, t.postingId] }), index("saved_job_postings_user_idx").on(t.userId, t.createdAt)],
);

/** jobsSyncRuns */
export const jobsSyncRuns = sqliteTable("jobs_sync_runs", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  source: text("source").notNull(),
  status: text("status").notNull(),
  startedAt: text("started_at").notNull(),
  finishedAt: text("finished_at"),
  fetchedCount: integer("fetched_count").notNull().default(0),
  insertedCount: integer("inserted_count").notNull().default(0),
  updatedCount: integer("updated_count").notNull().default(0),
  error: text("error"),
});
