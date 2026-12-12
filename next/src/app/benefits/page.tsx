import { formatPeriod } from "@/common/presentation/format";
import { catalogPage, PublicCatalogDisabled, PublicCatalogList } from "@/common/presentation/public-catalog";
import { CATEGORY_LABELS, PROGRAM_STATUS_LABELS } from "@/features/benefits/domain/enums";
import { getBenefitsContainer } from "@/features/benefits/benefits-container";
import { regionLabel } from "@/features/benefits/presentation/region-label";
import { BENEFITS_BASE, programPath } from "@/features/benefits/presentation/routes";
import { getFeatureFlags } from "@/features/registry";

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 청년 혜택 공개 목록. */
export default async function BenefitsListPage(props: {
  searchParams: Promise<Record<string, string | string[] | undefined>>;
}) {
  if (!(await getFeatureFlags().isEnabled("benefits"))) {
    return <PublicCatalogDisabled title="청년 혜택" />;
  }
  const raw = await props.searchParams;
  const page = catalogPage(raw.page);
  const container = getBenefitsContainer();
  const result = await container.searchPrograms.execute({
    filters: { statuses: ["upcoming", "open", "closed"] },
    page,
  });
  return (
    <PublicCatalogList
      heading="청년 혜택"
      total={result.total}
      page={result.page}
      totalPages={result.totalPages}
      basePath={BENEFITS_BASE}
      emptyCommand="npm run benefits:seed-demo 또는 npm run benefits:sync"
      items={result.items.map((item) => ({
        href: programPath(item.program.id),
        title: item.program.title,
        organization: item.program.organization,
        badge: `${PROGRAM_STATUS_LABELS[item.status]} · ${CATEGORY_LABELS[item.program.categoryId]}`,
        meta: `${regionLabel(item.program.regions)} · ${formatPeriod(item.program.applicationStart, item.program.applicationEnd)}`,
        summary: item.program.summary,
      }))}
    />
  );
}
