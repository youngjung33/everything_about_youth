import type { FeatureDefinition } from "@/common/application/feature-flags";

/** 청년 주거·자금. Flutter `FinanceModule.id` 와 같아야 한다. */
export const FINANCE_FEATURE_ID = "finance";

/** 기본 on */
export const financeFeature: FeatureDefinition = { id: FINANCE_FEATURE_ID, defaultEnabled: true };
