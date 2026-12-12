import { formatPeriod } from "@/common/presentation/format";
import { catalogPage, PublicCatalogDisabled, PublicCatalogList } from "@/common/presentation/public-catalog";
import { GUIDE_STATUS_LABELS, PROCEDURE_TYPE_LABELS } from "@/features/living/domain/enums";
import { getLivingContainer } from "@/features/living/living-container";
import { regionLabel } from "@/features/living/presentation/region-label";
import { guidePath, LIVING_BASE } from "@/features/living/presentation/routes";
import { getFeatureFlags } from "@/features/registry";

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 이사·생활 공개 목록. */
export default async function LivingListPage(props: {
  searchParams: Promise<Record<string, string | string[] | undefined>>;
}) {
  if (!(await getFeatureFlags().isEnabled("living"))) {
    return <PublicCatalogDisabled title="이사·생활" />;
  }
  const raw = await props.searchParams;
  const page = catalogPage(raw.page);
  const result = await getLivingContainer().searchGuides.execute({
    filters: { statuses: ["upcoming", "open", "closed"] },
    page,
  });
  return (
    <PublicCatalogList
      heading="이사·생활"
      total={result.total}
      page={result.page}
      totalPages={result.totalPages}
      basePath={LIVING_BASE}
      emptyCommand="npm run living:sync 또는 npm run living:seed-demo"
      items={result.items.map((item) => ({
        href: guidePath(item.program.id),
        title: item.program.title,
        organization: item.program.organization,
        badge: `${GUIDE_STATUS_LABELS[item.status]} · ${PROCEDURE_TYPE_LABELS[item.program.procedureTypeId]}`,
        meta: `${regionLabel(item.program.regions)} · ${formatPeriod(item.program.applicationStart, item.program.applicationEnd)}`,
        summary: item.program.summary,
      }))}
    />
  );
}
