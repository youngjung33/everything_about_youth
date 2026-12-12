import { AdminPageShell } from "@/features/admin/presentation/components/AdminPageShell";
import { guardAccountsPage, requireAdminSession } from "@/features/admin/presentation/admin-page-access";
import { AdminAccountsPanel } from "@/features/admin/presentation/components/AdminAccountsPanel";
import { adminDevDiagnosticsEnabled } from "@/features/admin/presentation/admin-dev-diagnostics";

/** 요청마다 최신 관리자 화면을 연다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 관리자 계정 관리 화면. */
export default async function AdminAccountsPage() {
  const session = await requireAdminSession();
  guardAccountsPage(session);
  return (
    <AdminPageShell session={session}>
      <AdminAccountsPanel
        actorRole={session.role}
        actorPermissions={session.permissions}
        devDiagnostics={adminDevDiagnosticsEnabled(session)}
      />
    </AdminPageShell>
  );
}