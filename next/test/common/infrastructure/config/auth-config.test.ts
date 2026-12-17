import { describe, expect, it } from "vitest";
import { loadAuthConfig } from "@/common/infrastructure/config/auth-config";

describe("loadAuthConfig", () => {
  it("없거나 폐기된 개발 키면 시작하지 않는다", () => {
    expect(() => loadAuthConfig({ NODE_ENV: "production" })).toThrow("JWT_SECRET");
    expect(() => loadAuthConfig({ NODE_ENV: "development" })).toThrow("JWT_SECRET");
    expect(() => loadAuthConfig({ NODE_ENV: "production", JWT_SECRET: "" })).toThrow("JWT_SECRET");
    expect(() => loadAuthConfig({ NODE_ENV: "production", JWT_SECRET: "short" })).toThrow("32자");
    expect(() =>
      loadAuthConfig({
        NODE_ENV: "development",
        JWT_SECRET: "dev-only-insecure-secret-do-not-use-in-production",
      }),
    ).toThrow("폐기된");
  });

  it("너무 짧은 만료 시간은 거절한다", () => {
    expect(() => loadAuthConfig({ JWT_SECRET: "x".repeat(40), JWT_ACCESS_TTL_SEC: "1" })).toThrow();
  });

  it("개발에서도 긴 키와 기본 TTL 을 읽는다", () => {
    const c = loadAuthConfig({ NODE_ENV: "development", JWT_SECRET: "x".repeat(40) });
    expect(c.secret).toBe("x".repeat(40));
    expect(c).toMatchObject({ accessTtlSec: 900, refreshTtlSec: 30 * 24 * 3600 });
  });

  it("운영에서 충분히 긴 키와 TTL 설정을 읽는다", () => {
    const c = loadAuthConfig({
      NODE_ENV: "production",
      JWT_SECRET: "x".repeat(40),
      JWT_ACCESS_TTL_SEC: "60",
      JWT_ISSUER: "me",
    });
    expect(c).toMatchObject({ secret: "x".repeat(40), accessTtlSec: 60, issuer: "me" });
  });
});
