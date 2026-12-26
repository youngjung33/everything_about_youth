import { notFound } from "next/navigation";
import { formatArea, formatDate, formatPeriod, formatWon } from "@/common/presentation/format";
import { DETAIL_VERIFICATION_FOOTER } from "@/common/presentation/service-copy";
import { PublicCatalogDetail, PublicCatalogDisabled } from "@/common/presentation/public-catalog";
import { HOUSING_TYPE_LABELS, NOTICE_STATUS_LABELS, SOURCE_LABELS, SUPPLY_TYPE_LABELS } from "@/features/housing/domain/enums";
import { getHousingContainer } from "@/features/housing/housing-container";
import { regionLabel } from "@/features/housing/presentation/region-label";
import { displayAnnouncementDate, displayEligibilityText } from "@/features/housing/presentation/catalog-copy";
import { HOUSING_BASE } from "@/features/housing/presentation/routes";
import { getFeatureFlags } from "@/features/registry";

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 임대주택 공개 상세. */
export default async function NoticeDetailPage(props: PageProps<"/housing/notices/[id]">) {
  if (!(await getFeatureFlags().isEnabled("housing"))) {
    return <PublicCatalogDisabled title="임대주택" />;
  }
  const { id } = await props.params;
  const housing = getHousingContainer();
  housing.keepFresh.kick();
  const item = await housing.getNoticeDetail.execute(id);
  if (!item) notFound();
  const { notice, status } = item;
  return (
    <PublicCatalogDetail
      listHref={HOUSING_BASE}
      title={notice.title}
      badges={[NOTICE_STATUS_LABELS[status], SUPPLY_TYPE_LABELS[notice.supplyType], ...notice.housingTypes.map((h) => HOUSING_TYPE_LABELS[h])]}
      summary={displayEligibilityText(
        notice.eligibilityText,
        notice.applicationStart,
        notice.applicationEnd,
        notice.title,
      )}
      facts={[
        { label: "기관", value: notice.organization },
        { label: "지역", value: regionLabel(notice.regions) },
        { label: "접수 기간", value: formatPeriod(notice.applicationStart, notice.applicationEnd) },
        {
          label: "공고일",
          value: formatDate(
            displayAnnouncementDate(notice.announcementDate, notice.applicationStart, notice.applicationEnd, notice.title),
          ),
        },
        { label: "당첨자 발표", value: formatDate(notice.winnerAnnouncementDate) },
        { label: "공급 세대", value: notice.totalHouseholds !== null ? `${notice.totalHouseholds.toLocaleString("ko-KR")}세대` : "-" },
        { label: "출처", value: [...new Set(notice.sources.map((s) => SOURCE_LABELS[s.source]))].join(", ") || "-" },
      ]}
      url={notice.url}
      footer={DETAIL_VERIFICATION_FOOTER}
    >
      {notice.complexes.length > 0 && (
        <section className="panel">
          <h2>단지 · 세대유형</h2>
          {notice.complexes.map((complex, i) => (
            <div key={i} className="complex">
              <h3>
                {complex.name ?? "단지"} <small>{HOUSING_TYPE_LABELS[complex.housingType]}</small>
              </h3>
              <p className="hint">
                {complex.address ?? "주소 미상"}
                {complex.households !== null && ` · ${complex.households.toLocaleString("ko-KR")}세대`}
              </p>
              {complex.units.length > 0 && (
                <div className="table-wrap">
                  <table>
                    <thead>
                      <tr>
                        <th>유형</th>
                        <th>전용면적</th>
                        <th>세대수</th>
                        <th>보증금/분양가</th>
                        <th>월 임대료</th>
                      </tr>
                    </thead>
                    <tbody>
                      {complex.units.map((unit, j) => (
                        <tr key={j}>
                          <td>{unit.name ?? "-"}</td>
                          <td>{formatArea(unit.exclusiveAreaM2)}</td>
                          <td>{unit.households ?? "-"}</td>
                          <td>{formatWon(unit.deposit)}</td>
                          <td>{formatWon(unit.monthlyRent)}</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </div>
          ))}
        </section>
      )}
    </PublicCatalogDetail>
  );
}
