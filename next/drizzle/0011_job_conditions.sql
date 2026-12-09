ALTER TABLE `job_postings` ADD `career_level` text;
--> statement-breakpoint
ALTER TABLE `job_postings` ADD `education_level` text;
--> statement-breakpoint
ALTER TABLE `job_postings` ADD `pay_label` text;
--> statement-breakpoint
CREATE INDEX `job_postings_career_level_idx` ON `job_postings` (`career_level`);
