import { AdminPageShell } from "@/features/admin/presentation/components/AdminPageShell";
import { guardSyncPage, requireAdminSession, syncPageFlags } from "@/features/admin/presentation/admin-page-access";
import { AdminSyncAccessNotices } from "@/features/admin/presentation/components/AdminSyncAccessNotices";
import { formatAdminSyncErrorText } from "@/features/admin/presentation/admin-sync-presentation";
import { SOURCE_LABELS } from "@/features/finance/domain/enums";
import { getFinanceContainer } from "@/features/finance/finance-container";
import { AdminSyncButtonClient } from "@/common/presentation/admin-sync-button-client";
import { FINANCE_SYNC_API_PATH } from "@/features/finance/presentation/routes";
import { AdminSyncRecentRunsTable } from "@/features/admin/presentation/components/AdminSyncRecentRunsTable";
import { AdminSyncSourcesTable } from "@/features/admin/presentation/components/AdminSyncSourcesTable";
import { toAdminSyncRunRow, toAdminSyncSourceRow } from "@/features/admin/presentation/admin-sync-table-rows";

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

const STATUS_LABEL: Record<string, string> = {
  running: "실행 중",
  success: "성공",
  failed: "실패",
  skipped: "건너뜀",
};

function formatTime(iso: string | null): string {
  if (!iso) return "-";
  return new Date(iso).toLocaleString("ko-KR", { timeZone: "Asia/Seoul", hour12: false });
}

/** 주거·자금 공고·데이터 수집 관리 화면. */
export default async function FinanceSyncAdminPage() {
  const session = await requireAdminSession();
  guardSyncPage(session, "finance");
  const access = syncPageFlags(session.permissions, "finance");
  const container = getFinanceContainer();
  const [latest, recent] = await Promise.all([container.syncRuns.latestPerSource(), container.syncRuns.listRecent(20)]);
  const latestBySource = new Map(latest.map((r) => [r.source, r]));

  return (
    <AdminPageShell session={session}>
    <div className="detail">
      <h1>청년 주거·자금 수집 현황</h1>
      <p className="hint">
        CLI: <code>npm run finance:sync</code> / <code>npm run finance:sync -- --source=curated</code> /{" "}
        <code>npm run finance:sync -- --source=ontong-finance</code>
      </p>
      <AdminSyncAccessNotices session={session} access={access} />
      {access.canTrigger && (
        <div className="btn-container">
          <AdminSyncButtonClient apiPath={FINANCE_SYNC_API_PATH} label="전체 수집" />
        </div>
      )}

      {access.canViewSources && (
        <AdminSyncSourcesTable
          showTriggerColumn={access.canTrigger}
          rows={container.allSources.map((s) => {
            const availability = s.checkAvailability();
            const run = latestBySource.get(s.id);
            return toAdminSyncSourceRow({
              sourceId: s.id,
              sourceTitle: SOURCE_LABELS[s.id],
              available: availability.available,
              unavailableReason: availability.reason,
              run: run
                ? {
                    finishedAt: run.finishedAt,
                    startedAt: run.startedAt,
                    status: run.status,
                    fetchedCount: run.fetchedCount,
                    insertedCount: run.insertedCount,
                    updatedCount: run.updatedCount,
                    error: run.error,
                  }
                : null,
              statusLabel: run ? (STATUS_LABEL[run.status] ?? run.status) : "-",
              session,
              canViewRuns: access.canViewRuns,
              trigger: access.canTrigger && availability.available ? <AdminSyncButtonClient apiPath={FINANCE_SYNC_API_PATH} source={s.id} label="수집" /> : undefined,
            });
          })}
        />
      )}

      {access.canViewRuns && (
        <AdminSyncRecentRunsTable
          rows={recent.map((r) =>
            toAdminSyncRunRow({
              id: r.id,
              source: r.source,
              startedAt: r.startedAt,
              startedAtDisplay: formatTime(r.startedAt),
              status: r.status,
              statusLabel: STATUS_LABEL[r.status] ?? r.status,
              fetchedCount: r.fetchedCount,
              insertedCount: r.insertedCount,
              updatedCount: r.updatedCount,
              errorText: formatAdminSyncErrorText(r.error, session, access.canViewRuns),
            }),
          )}
        />
      )}
    </div>
    </AdminPageShell>
  );
}


