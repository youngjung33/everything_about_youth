import { notFound } from "next/navigation";
import { formatDate, formatPeriod } from "@/common/presentation/format";
import { DETAIL_VERIFICATION_FOOTER } from "@/common/presentation/service-copy";
import { PublicCatalogDetail, PublicCatalogDisabled } from "@/common/presentation/public-catalog";
import { PRODUCT_TYPE_LABELS, SCHEME_STATUS_LABELS, SOURCE_LABELS } from "@/features/finance/domain/enums";
import { getFinanceContainer } from "@/features/finance/finance-container";
import { regionLabel } from "@/features/finance/presentation/region-label";
import { FINANCE_BASE } from "@/features/finance/presentation/routes";
import { getFeatureFlags } from "@/features/registry";

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 청년 주거·자금 공개 상세. */
export default async function FinanceDetailPage(props: { params: Promise<{ id: string }> }) {
  if (!(await getFeatureFlags().isEnabled("finance"))) {
    return <PublicCatalogDisabled title="청년 주거·자금" />;
  }
  const { id } = await props.params;
  const item = await getFinanceContainer().getSchemeDetail.execute(id);
  if (!item) notFound();
  const scheme = item.program;
  return (
    <PublicCatalogDetail
      listHref={FINANCE_BASE}
      title={scheme.title}
      badges={[SCHEME_STATUS_LABELS[item.status], PRODUCT_TYPE_LABELS[scheme.productTypeId]]}
      summary={scheme.summary}
      facts={[
        { label: "기관", value: scheme.organization },
        { label: "지역", value: regionLabel(scheme.regions) },
        { label: "신청 기간", value: formatPeriod(scheme.applicationStart, scheme.applicationEnd) },
        { label: "공고일", value: formatDate(scheme.announcementDate) },
        { label: "출처", value: scheme.sources.map((s) => SOURCE_LABELS[s.source]).join(", ") || "-" },
      ]}
      url={scheme.url}
      footer={DETAIL_VERIFICATION_FOOTER}
    />
  );
}
