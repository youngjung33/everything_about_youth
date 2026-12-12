import { formatPeriod } from "@/common/presentation/format";
import { catalogPage, PublicCatalogDisabled, PublicCatalogList } from "@/common/presentation/public-catalog";
import { HIRE_TYPE_LABELS, POSTING_STATUS_LABELS } from "@/features/jobs/domain/enums";
import { getJobsContainer } from "@/features/jobs/jobs-container";
import { regionLabel } from "@/features/jobs/presentation/region-label";
import { JOBS_BASE, postingPath } from "@/features/jobs/presentation/routes";
import { getFeatureFlags } from "@/features/registry";

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 청년·공공 일자리 공개 목록. */
export default async function JobsListPage(props: {
  searchParams: Promise<Record<string, string | string[] | undefined>>;
}) {
  if (!(await getFeatureFlags().isEnabled("jobs"))) {
    return <PublicCatalogDisabled title="청년·공공 일자리" />;
  }
  const raw = await props.searchParams;
  const page = catalogPage(raw.page);
  const result = await getJobsContainer().searchPostings.execute({
    filters: { statuses: ["upcoming", "open", "closed"] },
    page,
  });
  return (
    <PublicCatalogList
      heading="청년·공공 일자리"
      total={result.total}
      page={result.page}
      totalPages={result.totalPages}
      basePath={JOBS_BASE}
      emptyCommand="npm run jobs:seed-demo 또는 npm run jobs:sync"
      items={result.items.map((item) => ({
        href: postingPath(item.program.id),
        title: item.program.title,
        organization: item.program.organization,
        badge: `${POSTING_STATUS_LABELS[item.status]} · ${HIRE_TYPE_LABELS[item.program.hireTypeId]}`,
        meta: `${regionLabel(item.program.regions)} · ${formatPeriod(item.program.applicationStart, item.program.applicationEnd)}`,
        summary: item.program.summary,
      }))}
    />
  );
}
