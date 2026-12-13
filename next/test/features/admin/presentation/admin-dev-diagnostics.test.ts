import { afterEach, describe, expect, it, vi } from "vitest";
import { permissionsForRole } from "@/features/admin/domain/permissions";
import { adminDevDiagnosticsEnabled } from "@/features/admin/presentation/admin-dev-diagnostics";
import type { AdminSessionView } from "@/features/admin/application/use-cases/verify-admin-session";

const superSession: AdminSessionView = {
  sessionId: "s",
  loginId: "ADMIN",
  role: "super",
  isRoot: true,
  permissions: permissionsForRole("super"),
};

describe("adminDevDiagnosticsEnabled", () => {
  afterEach(() => {
    vi.unstubAllEnvs();
  });

  it("production 에서는 진단을 끈다", () => {
    vi.stubEnv("NODE_ENV", "production");
    expect(adminDevDiagnosticsEnabled(superSession)).toBe(false);
  });

  it("개발의 최고 권한이면 진단을 켠다", () => {
    vi.stubEnv("NODE_ENV", "test");
    expect(adminDevDiagnosticsEnabled(superSession)).toBe(true);
  });
});
