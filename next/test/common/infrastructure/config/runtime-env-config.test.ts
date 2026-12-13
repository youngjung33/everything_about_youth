import { describe, expect, it } from "vitest";
import { loadRuntimeEnv } from "@/common/infrastructure/config/runtime-env-config";

describe("loadRuntimeEnv", () => {
  it("운영에서는 APP_ENV 가 없으면 거절한다", () => {
    expect(() => loadRuntimeEnv({ NODE_ENV: "production" })).toThrow(/APP_ENV/);
  });

  it("운영에서 APP_ENV=dev 이면 거절한다", () => {
    expect(() => loadRuntimeEnv({ NODE_ENV: "production", APP_ENV: "dev" })).toThrow(/APP_ENV/);
  });

  it("개발에서는 APP_ENV 없으면 dev", () => {
    expect(loadRuntimeEnv({ NODE_ENV: "development" }).appEnv).toBe("dev");
    expect(loadRuntimeEnv({}).appEnv).toBe("dev");
  });

  it("운영에서 stage·prod 는 허용한다", () => {
    expect(loadRuntimeEnv({ NODE_ENV: "production", APP_ENV: "stage" }).appEnv).toBe("stage");
    expect(loadRuntimeEnv({ NODE_ENV: "production", APP_ENV: "prod" }).appEnv).toBe("prod");
  });
});
