import { notFound } from "next/navigation";
import { formatDate, formatPeriod } from "@/common/presentation/format";
import { DETAIL_VERIFICATION_FOOTER } from "@/common/presentation/service-copy";
import { PublicCatalogDetail, PublicCatalogDisabled } from "@/common/presentation/public-catalog";
import { CATEGORY_LABELS, PROGRAM_STATUS_LABELS, SOURCE_LABELS } from "@/features/benefits/domain/enums";
import { getBenefitsContainer } from "@/features/benefits/benefits-container";
import { regionLabel } from "@/features/benefits/presentation/region-label";
import { BENEFITS_BASE } from "@/features/benefits/presentation/routes";
import { getFeatureFlags } from "@/features/registry";

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 청년 혜택 공개 상세. */
export default async function BenefitsDetailPage(props: { params: Promise<{ id: string }> }) {
  if (!(await getFeatureFlags().isEnabled("benefits"))) {
    return <PublicCatalogDisabled title="청년 혜택" />;
  }
  const { id } = await props.params;
  const item = await getBenefitsContainer().getProgramDetail.execute(id);
  if (!item) notFound();
  const program = item.program;
  return (
    <PublicCatalogDetail
      listHref={BENEFITS_BASE}
      title={program.title}
      badges={[PROGRAM_STATUS_LABELS[item.status], CATEGORY_LABELS[program.categoryId]]}
      summary={program.summary}
      facts={[
        { label: "기관", value: program.organization },
        { label: "지역", value: regionLabel(program.regions) },
        { label: "신청 기간", value: formatPeriod(program.applicationStart, program.applicationEnd) },
        { label: "공고일", value: formatDate(program.announcementDate) },
        { label: "출처", value: program.sources.map((s) => SOURCE_LABELS[s.source]).join(", ") || "-" },
      ]}
      url={program.url}
      footer={DETAIL_VERIFICATION_FOOTER}
    />
  );
}
