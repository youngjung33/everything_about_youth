import { formatPeriod } from "@/common/presentation/format";
import { catalogPage, PublicCatalogDisabled, PublicCatalogList } from "@/common/presentation/public-catalog";
import { PRODUCT_TYPE_LABELS, SCHEME_STATUS_LABELS } from "@/features/finance/domain/enums";
import { getFinanceContainer } from "@/features/finance/finance-container";
import { regionLabel } from "@/features/finance/presentation/region-label";
import { FINANCE_BASE, schemePath } from "@/features/finance/presentation/routes";
import { getFeatureFlags } from "@/features/registry";

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 청년 주거·자금 공개 목록. */
export default async function FinanceListPage(props: {
  searchParams: Promise<Record<string, string | string[] | undefined>>;
}) {
  if (!(await getFeatureFlags().isEnabled("finance"))) {
    return <PublicCatalogDisabled title="청년 주거·자금" />;
  }
  const raw = await props.searchParams;
  const page = catalogPage(raw.page);
  const result = await getFinanceContainer().searchSchemes.execute({
    filters: { statuses: ["upcoming", "open", "closed"] },
    page,
  });
  return (
    <PublicCatalogList
      heading="청년 주거·자금"
      total={result.total}
      page={result.page}
      totalPages={result.totalPages}
      basePath={FINANCE_BASE}
      emptyCommand="npm run finance:seed-demo 또는 npm run finance:sync"
      items={result.items.map((item) => ({
        href: schemePath(item.program.id),
        title: item.program.title,
        organization: item.program.organization,
        badge: `${SCHEME_STATUS_LABELS[item.status]} · ${PRODUCT_TYPE_LABELS[item.program.productTypeId]}`,
        meta: `${regionLabel(item.program.regions)} · ${formatPeriod(item.program.applicationStart, item.program.applicationEnd)}`,
        summary: item.program.summary,
      }))}
    />
  );
}
