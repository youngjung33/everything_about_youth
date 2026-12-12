import { notFound } from "next/navigation";
import { formatDate, formatPeriod } from "@/common/presentation/format";
import { JOBS_DETAIL_VERIFICATION_FOOTER } from "@/common/presentation/service-copy";
import { PublicCatalogDetail, PublicCatalogDisabled } from "@/common/presentation/public-catalog";
import { HIRE_TYPE_LABELS, POSTING_STATUS_LABELS, SOURCE_LABELS } from "@/features/jobs/domain/enums";
import { getJobsContainer } from "@/features/jobs/jobs-container";
import { regionLabel } from "@/features/jobs/presentation/region-label";
import { JOBS_BASE } from "@/features/jobs/presentation/routes";
import { getFeatureFlags } from "@/features/registry";

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 청년·공공 일자리 공개 상세. */
export default async function JobsDetailPage(props: { params: Promise<{ id: string }> }) {
  if (!(await getFeatureFlags().isEnabled("jobs"))) {
    return <PublicCatalogDisabled title="청년·공공 일자리" />;
  }
  const { id } = await props.params;
  const item = await getJobsContainer().getJobPostingDetail.execute(id);
  if (!item) notFound();
  const posting = item.program;
  return (
    <PublicCatalogDetail
      listHref={JOBS_BASE}
      title={posting.title}
      badges={[POSTING_STATUS_LABELS[item.status], HIRE_TYPE_LABELS[posting.hireTypeId]]}
      summary={posting.summary}
      facts={[
        { label: "기관", value: posting.organization },
        { label: "지역", value: regionLabel(posting.regions) },
        { label: "모집 기간", value: formatPeriod(posting.applicationStart, posting.applicationEnd) },
        { label: "공고일", value: formatDate(posting.announcementDate) },
        { label: "출처", value: posting.sources.map((s) => SOURCE_LABELS[s.source]).join(", ") || "-" },
      ]}
      url={posting.url}
      footer={JOBS_DETAIL_VERIFICATION_FOOTER}
    />
  );
}
