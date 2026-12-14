import { readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative } from "node:path";
import { describe, expect, it } from "vitest";

const ROOT = join(import.meta.dirname, "..", "..");

function collectTsFiles(dir: string): string[] {
  const out: string[] = [];
  for (const name of readdirSync(dir)) {
    const path = join(dir, name);
    const st = statSync(path);
    if (st.isDirectory()) {
      if (name === "node_modules" || name === ".next") continue;
      out.push(...collectTsFiles(path));
    } else if (/\.(ts|tsx)$/.test(name) && !/\.test\.(ts|tsx)$/.test(name)) {
      out.push(path);
    }
  }
  return out;
}

const importRe = /(?:import|export)\s+(?:type\s+)?(?:[\w*{}\s,]+\s+from\s+)?['"]([^'"]+)['"]/g;

function importsOf(file: string): string[] {
  const source = readFileSync(file, "utf8");
  const result: string[] = [];
  for (const m of source.matchAll(importRe)) result.push(m[1]!);
  return result;
}

const ENTRY_GLOBS = [
  join(ROOT, "src", "app"),
  join(ROOT, "src", "common", "presentation"),
  join(ROOT, "src", "features", "admin", "presentation"),
];

describe("common 조립 경계", () => {
  it("조립 진입점이 common infrastructure 를 직접 import 하면 실패한다", () => {
    const files = [
      join(ROOT, "src", "features", "registry.ts"),
      join(ROOT, "src", "instrumentation.ts"),
      join(ROOT, "src", "contracts", "api-samples.ts"),
      join(ROOT, "src", "features", "admin", "admin-container.ts"),
    ];
    const bad: string[] = [];
    for (const file of files) {
      for (const target of importsOf(file)) {
        if (target.startsWith("@/common/infrastructure/") || target.includes("/common/infrastructure/")) {
          bad.push(`${relative(ROOT, file)}  ->  ${target}`);
        }
      }
      const source = readFileSync(file, "utf8");
      if (source.includes("./common/infrastructure/") || source.includes("../common/infrastructure/")) {
        bad.push(`${relative(ROOT, file)}  ->  common/infrastructure`);
      }
    }
    expect(bad, `\n${bad.join("\n")}\n\n조립은 @/common/common-container 를 통하세요.`).toEqual([]);
  });

  it("app·presentation 은 common infrastructure 를 직접 import 하지 않는다", () => {
    const files: string[] = [];
    for (const entry of ENTRY_GLOBS) files.push(...collectTsFiles(entry));

    const bad: string[] = [];
    for (const file of files) {
      for (const target of importsOf(file)) {
        if (target.startsWith("@/common/infrastructure/") || target.includes("/common/infrastructure/")) {
          bad.push(`${relative(ROOT, file)}  ->  ${target}`);
        }
      }
    }
    expect(bad, `\n${bad.join("\n")}\n\n조립은 @/common/common-container 를 통하세요.`).toEqual([]);
  });

  it("common-container 가 공통 조립을 한곳에서 내보낸다", () => {
    const source = readFileSync(join(ROOT, "src", "common", "common-container.ts"), "utf8");
    expect(source).toContain("getCommonContainer");
    expect(source).toContain("getAuthService");
    expect(source).toContain("getRuntimeEnv");
    expect(source).toContain("loadAppPolicy");
    expect(source).toContain("sqliteOf");
    expect(source).toContain("createFeatureFlagStore");
    expect(source).toContain("loadAuthConfig");
    expect(source).toContain("./infrastructure/container");
  });
});
