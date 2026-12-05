import type { FeatureState } from "@/common/application/feature-flags";

/** 서비스 켜기 화면 한 줄 */
export interface FeatureFlagRow {
  id: string; // 서비스 id
  label: string; // 화면 이름
  enabled: boolean; // 지금 켜짐
  defaultEnabled: boolean; // 코드 기본값
  overridden: boolean; // 운영자가 덮어썼는지
}

/** 서비스 id 표시 이름. 등록되지 않은 id 는 id 그대로 쓴다. */
export const FEATURE_FLAG_LABELS: Record<string, string> = {
  housing: "임대주택",
  benefits: "청년 혜택",
  finance: "청년 주거·자금",
  jobs: "청년·공공 일자리",
  living: "이사·생활",
};

/** 켜기·끄기 또는 기본값으로 되돌리기 */
export type FeatureFlagCommand = { id: string; reset: true } | { id: string; enabled: boolean };

/** 저장소가 이해하는 최소 쓰기 */
export interface FeatureFlagWriter {
  set(id: string, enabled: boolean): Promise<void>; // 켜짐 덮어쓰기
  reset(id: string): Promise<void>; // 덮어쓰기 삭제
}

/** 저장소 상태를 화면 행으로 만든다. */
export function featureFlagRows(states: readonly FeatureState[]): FeatureFlagRow[] {
  return states.map((state) => ({
    id: state.id,
    label: FEATURE_FLAG_LABELS[state.id] ?? state.id,
    enabled: state.enabled,
    defaultEnabled: state.defaultEnabled,
    overridden: state.overridden,
  }));
}

/** 요청 본문을 명령으로 읽는다. id 가 없거나 켜짐 값이 아니면 거절한다. */
export function parseFeatureFlagCommand(body: unknown): FeatureFlagCommand {
  if (!body || typeof body !== "object") throw new Error("요청 본문이 없습니다.");
  const raw = body as { id?: unknown; enabled?: unknown; reset?: unknown };
  const id = typeof raw.id === "string" ? raw.id.trim() : "";
  if (!id) throw new Error("서비스 id 가 없습니다.");
  if (raw.reset === true) return { id, reset: true };
  if (typeof raw.enabled !== "boolean") throw new Error("켜짐 값이 없습니다.");
  return { id, enabled: raw.enabled };
}

/** reset 이면 기본값으로 되돌리고, 아니면 켜짐 값을 저장한다. */
export async function applyFeatureFlagCommand(flags: FeatureFlagWriter, command: FeatureFlagCommand): Promise<void> {
  if ("reset" in command) await flags.reset(command.id);
  else await flags.set(command.id, command.enabled);
}
