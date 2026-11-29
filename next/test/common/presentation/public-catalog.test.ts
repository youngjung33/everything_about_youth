import fs from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { catalogPage } from "@/common/presentation/catalog-page";
import { SECTIONS } from "@/app/sections";

const root = path.resolve(import.meta.dirname, "../../..");

describe("공개 목록 페이지 번호", () => {
  it("0·문자·빈 값·상한을 넘으면 1로 되돌린다", () => {
    expect(catalogPage("0")).toBe(1);
    expect(catalogPage("abc")).toBe(1);
    expect(catalogPage("")).toBe(1);
    expect(catalogPage(undefined)).toBe(1);
    expect(catalogPage("1001")).toBe(1);
    expect(catalogPage(["-3"])).toBe(1);
  });

  it("양의 정수 페이지를 그대로 쓴다", () => {
    expect(catalogPage("2")).toBe(2);
    expect(catalogPage(["12"])).toBe(12);
  });
});

describe("공개 섹션 페이지", () => {
  it("목록 href 에 page.tsx 가 없으면 실패", () => {
    for (const section of SECTIONS) {
      const page = path.join(root, "src", "app", section.href.replace(/^\//, ""), "page.tsx");
      expect(fs.existsSync(page), section.href).toBe(true);
    }
  });

  it("혜택·자금·일자리·생활 상세 page.tsx 가 있다", () => {
    const details = [
      "src/app/benefits/programs/[id]/page.tsx",
      "src/app/finance/schemes/[id]/page.tsx",
      "src/app/jobs/postings/[id]/page.tsx",
      "src/app/living/guides/[id]/page.tsx",
    ];
    for (const rel of details) {
      expect(fs.existsSync(path.join(root, rel)), rel).toBe(true);
    }
  });
});

describe("seed-demo 스크립트", () => {
  it("benefits:seed-demo 가 package.json 에 없으면 실패", () => {
    const pkg = JSON.parse(fs.readFileSync(path.join(root, "package.json"), "utf8")) as {
      scripts: Record<string, string>;
    };
    expect(pkg.scripts["benefits:seed-demo"]).toBe("tsx scripts/benefits/seed-demo.ts");
    expect(fs.existsSync(path.join(root, "scripts/benefits/seed-demo.ts"))).toBe(true);
  });
});
