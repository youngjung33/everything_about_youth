import { collectSourceLines } from "@/features/admin/presentation/admin-manual-collect";
import { AdminManualCollectPanel } from "@/features/admin/presentation/components/AdminManualCollectPanel";
import { AdminPageShell } from "@/features/admin/presentation/components/AdminPageShell";
import { guardManualCollect, requireAdminSession } from "@/features/admin/presentation/admin-page-access";
import { getBenefitsContainer } from "@/features/benefits/benefits-container";
import { getFinanceContainer } from "@/features/finance/finance-container";
import { getHousingContainer } from "@/features/housing/housing-container";
import { getJobsContainer } from "@/features/jobs/jobs-container";
import { getLivingContainer } from "@/features/living/living-container";

export const dynamic = "force-dynamic";

/** 최고 관리자가 다섯 섹션을 지금 수집하는 화면. */
export default async function AdminCollectPage() {
  const session = await requireAdminSession();
  guardManualCollect(session);
  const [housing, benefits, finance, jobs, living] = await Promise.all([
    getHousingContainer().syncRuns.latestPerSource(),
    getBenefitsContainer().syncRuns.latestPerSource(),
    getFinanceContainer().syncRuns.latestPerSource(),
    getJobsContainer().syncRuns.latestPerSource(),
    getLivingContainer().syncRuns.latestPerSource(),
  ]);
  const sourceLines = {
    housing: collectSourceLines("housing", housing),
    benefits: collectSourceLines("benefits", benefits),
    finance: collectSourceLines("finance", finance),
    jobs: collectSourceLines("jobs", jobs),
    living: collectSourceLines("living", living),
  };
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
        <AdminManualCollectPanel sourceLines={sourceLines} />
      </div>
    </AdminPageShell>
  );
}
