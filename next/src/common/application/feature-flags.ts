import type { Clock, Logger } from "./system";

/** 서비스(섹션) 하나의 정의. 기본값은 코드에 두고, 운영 중 바꾼 값(override)만 저장소에 둔다. */
export interface FeatureDefinition {
  id: string; // 기능 플래그 id
  defaultEnabled: boolean; // 기본 켜짐 여부
}

/** 운영자가 바꾼 켜짐/꺼짐 값 저장소. 저장소가 없거나 비어 있으면 [FeatureDefinition.defaultEnabled] 를 쓴다. */
export interface FeatureFlagStore {
  getOverrides(): Promise<Record<string, boolean>>; // 운영자 덮어쓰기 맵 조회
  setOverride(id: string, enabled: boolean, updatedAt: string): Promise<void>; // 기능 덮어쓰기 설정
  clearOverride(id: string): Promise<void>; // 기능 덮어쓰기 제거
}

/** 기능 on/off·사용자 메시지. */
export interface FeatureState {
  id: string; // 기능 플래그 id
  enabled: boolean; // 켜짐 여부
  defaultEnabled: boolean; // 기본 켜짐 여부
  /** 기본값이 아니라 운영자가 바꾼 값이면 true */
  overridden: boolean; // 기본값이 아니라 운영자가 바꾼 값이면 true
}

/** 등록되지 않은 feature id. */
export class UnknownFeatureError extends Error {
  constructor(public readonly featureId: string, known: string[]) {
    super(`알 수 없는 서비스입니다: ${featureId} (사용 가능: ${known.join(", ")})`);
  }
}

/**
 * 서비스 켜기/끄기. 앱은 이 값을 시작할 때 받아 와서 꺼진 서비스를 숨기고, 서버는 꺼진 서비스의 API 를 막는다.
 *
 * 저장소를 읽지 못해도 서비스 전체가 멈추지 않도록, 읽기 실패 시에는 기본값으로 동작한다.
 */
export class FeatureFlags {
  constructor(
    private readonly definitions: FeatureDefinition[],
    private readonly store: FeatureFlagStore,
    private readonly clock: Clock,
    private readonly logger?: Logger,
  ) {}

  private listCache: FeatureState[] | null = null; // set/reset 전까지 프로세스 안에서 목록을 재사용한다

  async list(): Promise<FeatureState[]> {
    if (this.listCache) return this.listCache;
    const overrides = await this.readOverrides();
    this.listCache = this.definitions.map((d) => {
      const overridden = Object.hasOwn(overrides, d.id);
      return {
        id: d.id,
        enabled: overridden ? overrides[d.id]! : d.defaultEnabled,
        defaultEnabled: d.defaultEnabled,
        overridden,
      };
    });
    return this.listCache;
  }

  /** 모르는 서비스는 꺼진 것으로 본다. */
  async isEnabled(id: string): Promise<boolean> {
    return (await this.list()).find((s) => s.id === id)?.enabled ?? false;
  }

  async set(id: string, enabled: boolean): Promise<void> {
    this.assertKnown(id);
    await this.store.setOverride(id, enabled, this.clock.now().toISOString());
    this.listCache = null;
  }

  /** 운영자가 바꾼 값을 지우고 기본값으로 되돌린다. */
  async reset(id: string): Promise<void> {
    this.assertKnown(id);
    await this.store.clearOverride(id);
    this.listCache = null;
  }

  private assertKnown(id: string): void {
    if (!this.definitions.some((d) => d.id === id)) {
      throw new UnknownFeatureError(id, this.definitions.map((d) => d.id));
    }
  }

  private async readOverrides(): Promise<Record<string, boolean>> {
    try {
      return await this.store.getOverrides();
    } catch (e) {
      this.logger?.warn(`[features] 설정을 읽지 못해 기본값을 사용합니다: ${e instanceof Error ? e.message : String(e)}`);
      return {};
    }
  }
}


