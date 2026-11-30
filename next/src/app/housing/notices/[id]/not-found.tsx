import { PublicCatalogNotFound } from "@/common/presentation/public-catalog";
import { HOUSING_BASE } from "@/features/housing/presentation/routes";

/** 없는 공고 상세일 때 404 UI. */
export default function NoticeNotFound() {
  return <PublicCatalogNotFound message="공고를 찾을 수 없습니다." listHref={HOUSING_BASE} />;
}
