/**
 * notices 테이블의 뒤집힌 접수기간·늦은 공고일·발췌를 정규화한다.
 * merge_key 는 바꾸지 않는다.
 *   npm run housing:repair-dates
 */
import { orderDateRange } from "@/common/domain/date";
import { loadConfig } from "@/common/infrastructure/config/env";
import { openSqlite } from "@/common/infrastructure/persistence/sqlite/client";
import {
  normalizeAnnouncementDate,
  normalizeEligibilityText,
} from "@/features/housing/domain/catalog-text";
import { loadEnv } from "../load-env";

loadEnv();
const config = loadConfig();
const conn = openSqlite(config.sqlitePath);

type NoticeRow = {
  id: string;
  title: string;
  application_start: string | null;
  application_end: string | null;
  announcement_date: string | null;
  eligibility_text: string | null;
};

const rows = conn.raw.prepare(
  `SELECT id, title, application_start, application_end, announcement_date, eligibility_text FROM notices`,
).all() as NoticeRow[];

const update = conn.raw.prepare(`
  UPDATE notices
  SET application_start = ?,
      application_end = ?,
      announcement_date = ?,
      eligibility_text = ?,
      updated_at = datetime('now')
  WHERE id = ?
`);

let inverted = 0;
let announcement = 0;
let eligibility = 0;
let touched = 0;

const tx = conn.raw.transaction(() => {
  for (const row of rows) {
    const ordered = orderDateRange(row.application_start, row.application_end);
    const nextAnnouncement = normalizeAnnouncementDate(
      row.announcement_date,
      ordered.start,
      ordered.end,
      row.title,
    );
    const nextEligibility = normalizeEligibilityText(
      row.eligibility_text,
      ordered.start,
      ordered.end,
      row.title,
    );

    const startChanged = ordered.start !== row.application_start || ordered.end !== row.application_end;
    const announcementChanged = nextAnnouncement !== row.announcement_date;
    const eligibilityChanged = nextEligibility !== row.eligibility_text;
    if (!startChanged && !announcementChanged && !eligibilityChanged) continue;

    if (startChanged) inverted += 1;
    if (announcementChanged) announcement += 1;
    if (eligibilityChanged) eligibility += 1;
    touched += 1;
    update.run(ordered.start, ordered.end, nextAnnouncement, nextEligibility, row.id);
  }
});

tx();
conn.close();

console.log(
  `housing repair 완료: rows=${touched} inverted=${inverted} announcement=${announcement} eligibility=${eligibility} db=${config.sqlitePath}`,
);
