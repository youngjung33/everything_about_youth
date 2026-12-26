import { formatPeriod } from "@/common/presentation/format";
import { catalogPage, PublicCatalogDisabled, PublicCatalogList } from "@/common/presentation/public-catalog";
import { NOTICE_STATUS_LABELS, SUPPLY_TYPE_LABELS } from "@/features/housing/domain/enums";
import { getHousingContainer } from "@/features/housing/housing-container";
import { regionLabel } from "@/features/housing/presentation/region-label";
import { displayEligibilityText } from "@/features/housing/presentation/catalog-copy";
import { HOUSING_BASE, noticePath } from "@/features/housing/presentation/routes";
import { getFeatureFlags } from "@/features/registry";

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 임대주택 공개 목록. */
export default async function HomePage(props: {
  searchParams: Promise<Record<string, string | string[] | undefined>>;
}) {
  if (!(await getFeatureFlags().isEnabled("housing"))) {
    return <PublicCatalogDisabled title="임대주택" />;
  }
  const raw = await props.searchParams;
  const page = catalogPage(raw.page);
  const housing = getHousingContainer();
  housing.keepFresh.kick();
  const result = await housing.searchNotices.execute({
    filters: { statuses: ["upcoming", "open", "closed"] },
    page,
  });
  return (
    <PublicCatalogList
      heading="임대주택"
      total={result.total}
      page={result.page}
      totalPages={result.totalPages}
      basePath={HOUSING_BASE}
      emptyCommand="npm run housing:seed-demo 또는 npm run housing:sync"
      items={result.items.map((item) => ({
        href: noticePath(item.notice.id),
        title: item.notice.title,
        organization: item.notice.organization,
        badge: `${NOTICE_STATUS_LABELS[item.status]} · ${SUPPLY_TYPE_LABELS[item.notice.supplyType]}`,
        meta: `${regionLabel(item.notice.regions)} · ${formatPeriod(item.notice.applicationStart, item.notice.applicationEnd)}`,
        summary: displayEligibilityText(
          item.notice.eligibilityText,
          item.notice.applicationStart,
          item.notice.applicationEnd,
          item.notice.title,
        ),
      }))}
    />
  );
}
