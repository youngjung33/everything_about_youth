/**
 * 앱·presentation 이 쓰는 공통 조립 진입점.
 * 구현은 `infrastructure/` 에만 있고, 섹션의 `<id>-container.ts` 와 같은 역할이다.
 */
export {
  createCommonContainer,
  getCommonContainer,
  type CommonContainer,
  type CommonOverrides,
} from "./infrastructure/container";
export { sqliteOf } from "./infrastructure/container";
export { getRuntimeEnv } from "./infrastructure/config/runtime-env-config";
export { loadAppPolicy } from "./infrastructure/config/app-policy-config";
export { loadAuthConfig } from "./infrastructure/config/auth-config";
export { createFeatureFlagStore } from "./infrastructure/persistence/create-stores";
export { getAuthClientStore, getAuthService, getSso } from "./infrastructure/auth/auth-container";
export type { AppEnv, RuntimeEnv } from "./application/runtime-env";
export type { AppPolicy } from "./application/app-policy";
