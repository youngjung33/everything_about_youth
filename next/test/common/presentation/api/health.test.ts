import { describe, expect, it } from "vitest";
import { handleHealth } from "@/common/presentation/api/health";

describe("handleHealth", () => {
  it("DB ping 이 실패하면 503", () => {
    const result = handleHealth({
      pingDatabase: () => false,
      runtimeEnv: { appEnv: "dev" },
    });
    expect(result.status).toBe(503);
    expect(result.body.ready).toBe(false);
    expect(result.body.checks.database).toBe("fail");
  });

  it("DB 가 있으면 ready true", () => {
    const result = handleHealth();
    expect(result.body.status).toBe("ok");
    expect(result.body.checks.database).toBe("ok");
    expect(result.body.ready).toBe(true);
    expect(result.status).toBe(200);
    expect(result.body.appEnv).toBeTruthy();
  });
});
