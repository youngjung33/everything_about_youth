import { getFeatureFlags } from "@/features/registry";
import { SECTIONS, type Section } from "./sections";

/**
 * 켜진 섹션만 남긴다. 헤더·홈이 꺼진 서비스 링크를 그리지 않게 한다.
 * 모르는 id 는 목록에 없으므로 빠진다.
 */
export function sectionsEnabled(sections: readonly Section[], enabledIds: ReadonlySet<string>): Section[] {
  return sections.filter((section) => enabledIds.has(section.id));
}

/** 기능 플래그가 켜진 공개 섹션. 읽기 실패 시 플래그 기본값을 따른다. */
export async function enabledSections(): Promise<Section[]> {
  const states = await getFeatureFlags().list();
  return sectionsEnabled(SECTIONS, new Set(states.filter((state) => state.enabled).map((state) => state.id)));
}
