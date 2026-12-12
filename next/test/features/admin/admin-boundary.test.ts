import { readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative } from "node:path";
import { describe, expect, it } from "vitest";

const ROOT = join(import.meta.dirname, "..", "..", "..");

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

const OTHER_FEATURES = ["housing", "benefits", "finance", "jobs", "living"];

describe("admin 조립 경계", () => {
  it("admin application 은 infrastructure 를 import 하지 않는다", () => {
    const files = collectTsFiles(join(ROOT, "src", "features", "admin", "application"));
    const bad: string[] = [];
    for (const file of files) {
      for (const target of importsOf(file)) {
        if (target.includes("/infrastructure/") || target.includes("\\infrastructure\\")) {
          bad.push(`${relative(ROOT, file)}  ->  ${target}`);
        }
      }
    }
    expect(bad, `\n${bad.join("\n")}\n`).toEqual([]);
  });

  it("admin 은 다른 섹션 feature 를 import 하지 않는다", () => {
    const files = collectTsFiles(join(ROOT, "src", "features", "admin"));
    const bad: string[] = [];
    for (const file of files) {
      for (const target of importsOf(file)) {
        if (OTHER_FEATURES.some((name) => target.startsWith(`@/features/${name}/`) || target.includes(`/features/${name}/`))) {
          bad.push(`${relative(ROOT, file)}  ->  ${target}`);
        }
      }
    }
    expect(bad, `\n${bad.join("\n")}\n`).toEqual([]);
  });

  it("admin application ports 가 존재한다", () => {
    const account = readFileSync(join(ROOT, "src", "features", "admin", "application", "ports", "admin-account-repository.ts"), "utf8");
    const session = readFileSync(join(ROOT, "src", "features", "admin", "application", "ports", "admin-session-repository.ts"), "utf8");
    expect(account).toContain("AdminAccountRepository");
    expect(session).toContain("AdminSessionRepository");
  });
});
