import { catalogUrl } from "@/features/living/domain/catalog-url";

/** 기관 첫 화면 URL 은 안내 링크로 쓰지 않는다. */
export function displayCatalogUrl(url: string | null): string | null {
  return catalogUrl(url);
}
