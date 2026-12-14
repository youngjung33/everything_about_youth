import { notFound } from "next/navigation";
import { formatDate, formatPeriod, stripMarkdown } from "@/common/presentation/format";
import { displayCatalogUrl } from "@/features/living/presentation/catalog-copy";
import { DETAIL_VERIFICATION_FOOTER } from "@/common/presentation/service-copy";
import { PublicCatalogDetail, PublicCatalogDisabled } from "@/common/presentation/public-catalog";
import { GUIDE_STATUS_LABELS, PROCEDURE_TYPE_LABELS, SOURCE_LABELS } from "@/features/living/domain/enums";
import { getLivingContainer } from "@/features/living/living-container";
import { regionLabel } from "@/features/living/presentation/region-label";
import { LIVING_BASE } from "@/features/living/presentation/routes";
import { getFeatureFlags } from "@/features/registry";

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 이사·생활 공개 상세. */
export default async function LivingDetailPage(props: { params: Promise<{ id: string }> }) {
  if (!(await getFeatureFlags().isEnabled("living"))) {
    return <PublicCatalogDisabled title="이사·생활" />;
  }
  const { id } = await props.params;
  const item = await getLivingContainer().getGuideDetail.execute(id);
  if (!item) notFound();
  const guide = item.program;
  return (
    <PublicCatalogDetail
      listHref={LIVING_BASE}
      title={guide.title}
      badges={[GUIDE_STATUS_LABELS[item.status], PROCEDURE_TYPE_LABELS[guide.procedureTypeId]]}
      summary={guide.summary}
      facts={[
        { label: "기관", value: guide.organization },
        { label: "지역", value: regionLabel(guide.regions) },
        { label: "기간", value: formatPeriod(guide.applicationStart, guide.applicationEnd) },
        { label: "안내일", value: formatDate(guide.announcementDate) },
        { label: "출처", value: guide.sources.map((s) => SOURCE_LABELS[s.source]).join(", ") || "-" },
      ]}
      url={displayCatalogUrl(guide.url)}
      footer={DETAIL_VERIFICATION_FOOTER}
    >
      {guide.checklistSteps.length > 0 && (
        <section className="panel">
          <h2>체크리스트</h2>
          <ol>
            {guide.checklistSteps.map((step) => (
              <li key={step.order}>
                <strong>{step.title}</strong>
                <p>{stripMarkdown(step.summary)}</p>
                {displayCatalogUrl(step.url) && (
                  <p>
                    <a href={displayCatalogUrl(step.url)!} target="_blank" rel="noreferrer">
                      관련 안내
                    </a>
                  </p>
                )}
              </li>
            ))}
          </ol>
        </section>
      )}
    </PublicCatalogDetail>
  );
}
