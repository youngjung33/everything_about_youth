import { featureFlagRows } from "@/features/admin/presentation/admin-feature-flags";
import { AdminFeatureFlagsPanel } from "@/features/admin/presentation/components/AdminFeatureFlagsPanel";
import { AdminPageShell } from "@/features/admin/presentation/components/AdminPageShell";
import { guardFeatureFlags, requireAdminSession } from "@/features/admin/presentation/admin-page-access";
import { getFeatureFlags } from "@/features/registry";

/** 요청마다 최신 관리자 화면을 연다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 최고 관리자가 서비스 켜짐을 바꾸는 화면. */
export default async function AdminFeaturesPage() {
  const session = await requireAdminSession();
  guardFeatureFlags(session);
  const rows = featureFlagRows(await getFeatureFlags().list());
  return (
    <AdminPageShell session={session}>
      <div className="admin-page">
        <header className="admin-page__header">
          <h1>서비스 켜기</h1>
          <p className="hint">
            끄면 앱 홈에서 숨기고, 그 서비스 API 는 503 이 됩니다. 앱은 다음에 시작할 때 반영합니다. 기본값은 운영자가 덮어쓴 값만 지웁니다.
          </p>
        </header>
        <AdminFeatureFlagsPanel rows={rows} />
      </div>
    </AdminPageShell>
  );
}
