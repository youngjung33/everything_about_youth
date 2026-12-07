import { SOURCE_LABELS as BENEFITS_SOURCE_LABELS } from "@/features/benefits/domain/enums";
import { BENEFITS_SYNC_ADMIN_PATH, BENEFITS_SYNC_API_PATH } from "@/features/benefits/presentation/routes";
import { SOURCE_LABELS as FINANCE_SOURCE_LABELS } from "@/features/finance/domain/enums";
import { FINANCE_SYNC_ADMIN_PATH, FINANCE_SYNC_API_PATH } from "@/features/finance/presentation/routes";
import { SOURCE_LABELS as HOUSING_SOURCE_LABELS } from "@/features/housing/domain/enums";
import { HOUSING_SYNC_ADMIN_PATH, HOUSING_SYNC_API_PATH } from "@/features/housing/presentation/routes";
import { SOURCE_LABELS as JOBS_SOURCE_LABELS } from "@/features/jobs/domain/enums";
import { JOBS_SYNC_ADMIN_PATH, JOBS_SYNC_API_PATH } from "@/features/jobs/presentation/routes";
import { SOURCE_LABELS as LIVING_SOURCE_LABELS } from "@/features/living/domain/enums";
import { LIVING_SYNC_ADMIN_PATH, LIVING_SYNC_API_PATH } from "@/features/living/presentation/routes";
import type { AdminSyncSection } from "../domain/permissions";

/** 수동 수집 한 섹션 */
export interface ManualCollectTarget {
  id: AdminSyncSection; // 섹션 id
  label: string; // 화면 이름
  apiPath: string; // POST 수집 API
  detailPath: string; // 소스별 수집 화면
}

/** 한 섹션의 최근 수집 실행 조각 */
export interface CollectRunSlice {
  source?: string; // 소스 id
  finishedAt: string | null; // 끝난 시각
  status: string; // 상태
  fetchedCount: number; // 가져온 건수
  error?: string | null; // 실패 이유
}

/** 수동 수집 화면에 펼칠 소스 한 줄 */
export interface CollectSourceLine {
  source: string; // 소스 id
  label: string; // 화면 이름
  line: string; // 마지막 실행 문장
}

const SOURCE_LABELS_BY_SECTION: Record<AdminSyncSection, Record<string, string>> = {
  housing: HOUSING_SOURCE_LABELS,
  benefits: BENEFITS_SOURCE_LABELS,
  finance: FINANCE_SOURCE_LABELS,
  jobs: JOBS_SOURCE_LABELS,
  living: LIVING_SOURCE_LABELS,
};

/** 소스 id 의 화면 이름. 등록되지 않은 id 는 id 그대로 쓴다. */
export function collectSourceLabel(section: AdminSyncSection, source: string): string {
  return SOURCE_LABELS_BY_SECTION[section][source] ?? source;
}

/** 수동 수집 화면에 보여줄 마지막 실행 */
export interface CollectLastRun {
  finishedAt: string | null; // 가장 최근 종료 시각
  status: string | null; // 그 실행의 상태
  fetched: number | null; // 그 실행이 가져온 건수
  error: string | null; // 실패 이유
}

/** 끝난 실행이 없으면 빈 값. 있으면 종료 시각이 가장 늦은 실행. */
export function latestCollectRun(runs: readonly CollectRunSlice[]): CollectLastRun {
  const finished = runs.filter((run) => run.finishedAt);
  if (finished.length === 0) return { finishedAt: null, status: null, fetched: null, error: null };
  const top = [...finished].sort((a, b) => (b.finishedAt ?? "").localeCompare(a.finishedAt ?? ""))[0];
  if (!top) return { finishedAt: null, status: null, fetched: null, error: null };
  const error = top.error?.trim() ? top.error.trim() : null;
  return { finishedAt: top.finishedAt, status: top.status, fetched: top.fetchedCount, error };
}

/** 마지막 실행을 화면 문장으로 만든다. */
export function formatCollectRun(run: CollectLastRun): string {
  if (!run.finishedAt) return "아직 수집 이력이 없습니다.";
  const when = new Date(run.finishedAt).toLocaleString("ko-KR", { timeZone: "Asia/Seoul", hour12: false });
  const base = `마지막 ${when} · ${run.status ?? "-"} · ${run.fetched ?? 0}건`;
  return run.error ? `${base} · ${run.error}` : base;
}

/** 소스별 마지막 실행. 끝난 실행만 남기고, 성공한 소스가 건너뛴 소스를 지우지 않는다. */
export function collectSourceLines(section: AdminSyncSection, runs: readonly CollectRunSlice[]): CollectSourceLine[] {
  return runs.flatMap((run) => {
    const source = run.source?.trim() ?? "";
    if (!source || !run.finishedAt) return [];
    const error = run.error?.trim() ? run.error.trim() : null;
    return [
      {
        source,
        label: collectSourceLabel(section, source),
        line: formatCollectRun({ finishedAt: run.finishedAt, status: run.status, fetched: run.fetchedCount, error }),
      },
    ];
  });
}

/** 최고 관리자 화면에서 한 번에 돌릴 다섯 섹션. */
export const MANUAL_COLLECT_TARGETS: readonly ManualCollectTarget[] = [
  { id: "housing", label: "임대주택", apiPath: HOUSING_SYNC_API_PATH, detailPath: HOUSING_SYNC_ADMIN_PATH },
  { id: "benefits", label: "청년 혜택", apiPath: BENEFITS_SYNC_API_PATH, detailPath: BENEFITS_SYNC_ADMIN_PATH },
  { id: "finance", label: "주거·자금", apiPath: FINANCE_SYNC_API_PATH, detailPath: FINANCE_SYNC_ADMIN_PATH },
  { id: "jobs", label: "일자리", apiPath: JOBS_SYNC_API_PATH, detailPath: JOBS_SYNC_ADMIN_PATH },
  { id: "living", label: "이사·생활", apiPath: LIVING_SYNC_API_PATH, detailPath: LIVING_SYNC_ADMIN_PATH },
];
