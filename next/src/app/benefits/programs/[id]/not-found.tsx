import { PublicCatalogNotFound } from "@/common/presentation/public-catalog";
import { BENEFITS_BASE } from "@/features/benefits/presentation/routes";

/** 없는 혜택 상세일 때 404 UI. */
export default function ProgramNotFound() {
  return <PublicCatalogNotFound message="혜택을 찾을 수 없습니다." listHref={BENEFITS_BASE} />;
}
