import { AdminManualCollectPanel } from "@/features/admin/presentation/components/AdminManualCollectPanel";
import { AdminPageShell } from "@/features/admin/presentation/components/AdminPageShell";
import { guardManualCollect, requireAdminSession } from "@/features/admin/presentation/admin-page-access";

export const dynamic = "force-dynamic";

/** 최고 관리자가 다섯 섹션을 지금 수집하는 화면. */
export default async function AdminCollectPage() {
  const session = await requireAdminSession();
  guardManualCollect(session);
  return (
    <AdminPageShell session={session}>
      <div className="admin-page">
        <header className="admin-page__header">
          <h1>수동 수집</h1>
          <p className="hint">
            서버가 켜져 있으면 주기 수집이 돌고, 터미널에서는 <code>npm run housing:sync</code> 같은 명령을 씁니다.
            이 화면은 최고 관리자가 지금 바로 가져올 때 씁니다.
          </p>
        </header>
        <AdminManualCollectPanel />
      </div>
    </AdminPageShell>
  );
}
