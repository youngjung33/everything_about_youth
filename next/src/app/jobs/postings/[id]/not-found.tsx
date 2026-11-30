import { PublicCatalogNotFound } from "@/common/presentation/public-catalog";
import { JOBS_BASE } from "@/features/jobs/presentation/routes";

/** 없는 채용 상세일 때 404 UI. */
export default function PostingNotFound() {
  return <PublicCatalogNotFound message="채용 공고를 찾을 수 없습니다." listHref={JOBS_BASE} />;
}
