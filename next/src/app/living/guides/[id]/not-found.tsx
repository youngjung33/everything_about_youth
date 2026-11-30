import { PublicCatalogNotFound } from "@/common/presentation/public-catalog";
import { LIVING_BASE } from "@/features/living/presentation/routes";

/** 없는 생활 안내 상세일 때 404 UI. */
export default function GuideNotFound() {
  return <PublicCatalogNotFound message="안내를 찾을 수 없습니다." listHref={LIVING_BASE} />;
}
