import type { FeatureDefinition } from "@/common/application/feature-flags";

/** 청년·공공 일자리. Flutter `JobsModule.id` 와 같아야 한다. */
export const JOBS_FEATURE_ID = "jobs";

/** 기본 on */
export const jobsFeature: FeatureDefinition = { id: JOBS_FEATURE_ID, defaultEnabled: true };
