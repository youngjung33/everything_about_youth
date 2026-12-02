import { BENEFITS_SYNC_ADMIN_PATH, BENEFITS_SYNC_API_PATH } from "@/features/benefits/presentation/routes";
import { FINANCE_SYNC_ADMIN_PATH, FINANCE_SYNC_API_PATH } from "@/features/finance/presentation/routes";
import { HOUSING_SYNC_ADMIN_PATH, HOUSING_SYNC_API_PATH } from "@/features/housing/presentation/routes";
import { JOBS_SYNC_ADMIN_PATH, JOBS_SYNC_API_PATH } from "@/features/jobs/presentation/routes";
import { LIVING_SYNC_ADMIN_PATH, LIVING_SYNC_API_PATH } from "@/features/living/presentation/routes";
import type { AdminSyncSection } from "../domain/permissions";

/** 수동 수집 한 섹션 */
export interface ManualCollectTarget {
  id: AdminSyncSection; // 섹션 id
  label: string; // 화면 이름
  apiPath: string; // POST 수집 API
  detailPath: string; // 소스별 수집 화면
}

/** 최고 관리자 화면에서 한 번에 돌릴 다섯 섹션. */
export const MANUAL_COLLECT_TARGETS: readonly ManualCollectTarget[] = [
  { id: "housing", label: "임대주택", apiPath: HOUSING_SYNC_API_PATH, detailPath: HOUSING_SYNC_ADMIN_PATH },
  { id: "benefits", label: "청년 혜택", apiPath: BENEFITS_SYNC_API_PATH, detailPath: BENEFITS_SYNC_ADMIN_PATH },
  { id: "finance", label: "주거·자금", apiPath: FINANCE_SYNC_API_PATH, detailPath: FINANCE_SYNC_ADMIN_PATH },
  { id: "jobs", label: "일자리", apiPath: JOBS_SYNC_API_PATH, detailPath: JOBS_SYNC_ADMIN_PATH },
  { id: "living", label: "이사·생활", apiPath: LIVING_SYNC_API_PATH, detailPath: LIVING_SYNC_ADMIN_PATH },
];
