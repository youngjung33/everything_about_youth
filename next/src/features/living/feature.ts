import type { FeatureDefinition } from "@/common/application/feature-flags";

/** 이사·생활. Flutter `LivingModule.id` 와 같아야 한다. */
export const LIVING_FEATURE_ID = "living";

/** 기본 on */
export const livingFeature: FeatureDefinition = { id: LIVING_FEATURE_ID, defaultEnabled: true };
