import { PublicCatalogNotFound } from "@/common/presentation/public-catalog";
import { FINANCE_BASE } from "@/features/finance/presentation/routes";

/** 없는 제도 상세일 때 404 UI. */
export default function SchemeNotFound() {
  return <PublicCatalogNotFound message="제도를 찾을 수 없습니다." listHref={FINANCE_BASE} />;
}
