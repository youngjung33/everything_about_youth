import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterEach, describe, expect, it } from "vitest";
import { createCommonContainer } from "@/common/infrastructure/container";

const dirs: string[] = [];

afterEach(() => {
  for (const dir of dirs.splice(0)) rmSync(dir, { recursive: true, force: true });
});

function tempSqlitePath(): string {
  const dir = mkdtempSync(join(tmpdir(), "eay-common-"));
  dirs.push(dir);
  return join(dir, "app.db");
}

describe("createCommonContainer", () => {
  it("닫힌 SQLite 는 pingDatabase 가 false", () => {
    const common = createCommonContainer({ config: { sqlitePath: tempSqlitePath() } });
    common.close();
    expect(common.pingDatabase()).toBe(false);
  });

  it("열린 SQLite 는 pingDatabase 가 true 이고 runtimeEnv·appPolicy 를 담는다", () => {
    const common = createCommonContainer({ config: { sqlitePath: tempSqlitePath() } });
    expect(common.pingDatabase()).toBe(true);
    expect(common.runtimeEnv.appEnv).toMatch(/^(dev|stage|prod)$/);
    expect(common.appPolicy.minVersion).toHaveLength(3);
    common.close();
  });
});
