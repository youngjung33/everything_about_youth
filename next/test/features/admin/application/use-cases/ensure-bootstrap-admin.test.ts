import { describe, expect, it } from "vitest";
import { openSqlite, runMigrations } from "@/common/infrastructure/persistence/sqlite/client";
import { systemClock } from "@/common/application/system";
import { ensureBootstrapAdmin } from "@/features/admin/application/use-cases/ensure-bootstrap-admin";
import { hashRetiredDevAdminPassword, verifyAdminPassword } from "@/features/admin/domain/password";
import { createAdminRepositories } from "@/features/admin/infrastructure/persistence/sqlite/admin-repositories";
import { insertTestAdmin } from "../../admin-db-fixture";

const BOOT = { loginId: "ADMIN", password: "bootstrap-pass" };

describe("ensureBootstrapAdmin", () => {
  it("개발 기본 비밀번호가 저장돼 있으면 그대로 두면 실패한다", async () => {
    const conn = openSqlite(":memory:");
    runMigrations(conn.db);
    const { accounts } = createAdminRepositories(conn.db, systemClock);
    await insertTestAdmin(accounts, "ADMIN", "super", "ignored", { isRoot: true });
    await accounts.updatePassword("ADMIN", hashRetiredDevAdminPassword(), "t");
    await insertTestAdmin(accounts, "UIVIEWER", "viewer");
    const viewerHash = await accounts.findPasswordHash("UIVIEWER");
    await ensureBootstrapAdmin(accounts, "t2", BOOT);
    const rootHash = await accounts.findPasswordHash("ADMIN");
    expect(verifyAdminPassword("123456", rootHash!)).toBe(false);
    expect(verifyAdminPassword(BOOT.password, rootHash!)).toBe(true);
    expect(await accounts.findPasswordHash("UIVIEWER")).toBe(viewerHash);
    conn.close();
  });

  it("로그인 id 가 짧으면 거절한다", async () => {
    const conn = openSqlite(":memory:");
    runMigrations(conn.db);
    const { accounts } = createAdminRepositories(conn.db, systemClock);
    await expect(ensureBootstrapAdmin(accounts, "t", { loginId: "A", password: BOOT.password })).rejects.toThrow(
      /로그인 id/,
    );
    expect(accounts.count()).toBe(0);
    conn.close();
  });

  it("비밀번호가 짧으면 거절한다", async () => {
    const conn = openSqlite(":memory:");
    runMigrations(conn.db);
    const { accounts } = createAdminRepositories(conn.db, systemClock);
    await expect(ensureBootstrapAdmin(accounts, "t", { loginId: "ADMIN", password: "123" })).rejects.toThrow();
    expect(accounts.count()).toBe(0);
    conn.close();
  });

  it("이미 계정이 있으면 추가하지 않는다", async () => {
    const conn = openSqlite(":memory:");
    runMigrations(conn.db);
    const { accounts } = createAdminRepositories(conn.db, systemClock);
    await insertTestAdmin(accounts, "existing", "admin");
    expect(accounts.count()).toBe(1);
    await ensureBootstrapAdmin(accounts, "t", BOOT);
    expect(accounts.count()).toBe(1);
    conn.close();
  });

  it("빈 DB 에 루트 super 를 넣는다", async () => {
    const conn = openSqlite(":memory:");
    runMigrations(conn.db);
    const { accounts } = createAdminRepositories(conn.db, systemClock);
    await ensureBootstrapAdmin(accounts, "t", BOOT);
    const row = await accounts.findByLoginId("ADMIN");
    expect(row?.role).toBe("super");
    expect(row?.isRoot).toBe(true);
    const hash = await accounts.findPasswordHash("ADMIN");
    expect(verifyAdminPassword(BOOT.password, hash!)).toBe(true);
    conn.close();
  });
});
