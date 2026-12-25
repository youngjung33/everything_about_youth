import fs from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { sectionsEnabled } from "@/app/enabled-sections";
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

describe("켜진 섹션만 내비에 남긴다", () => {
  it("켜진 id 가 없으면 링크가 없다", () => {
    expect(sectionsEnabled(SECTIONS, new Set())).toEqual([]);
  });

  it("꺼진 섹션과 모르는 id 는 빠진다", () => {
    const visible = sectionsEnabled(SECTIONS, new Set(["benefits", "jobs", "unknown"]));
    expect(visible.map((section) => section.id)).toEqual(["benefits", "jobs"]);
  });

  it("다섯 섹션이 모두 켜지면 등록 순서를 유지한다", () => {
    const visible = sectionsEnabled(SECTIONS, new Set(SECTIONS.map((section) => section.id)));
    expect(visible.map((section) => section.id)).toEqual(SECTIONS.map((section) => section.id));
  });
});

describe("공개 섹션 페이지", () => {
  it("공개 섹션 layout 메타가 없으면 실패", () => {
    for (const section of SECTIONS) {
      const layout = path.join(root, "src", "app", section.href.replace(/^\//, ""), "layout.tsx");
      expect(fs.existsSync(layout), section.href).toBe(true);
      const source = fs.readFileSync(layout, "utf8");
      expect(source, layout).toContain("export const metadata");
      expect(source, layout).toContain(`${section.title} | 청년의 모든 것`);
      expect(source, layout).toContain('export const dynamic = "force-dynamic"');
    }
  });

  it("임대주택 공개 화면에 필터·내 조건 UI 가 있으면 실패", () => {
    const files = ["src/app/housing/page.tsx", "src/app/housing/notices/[id]/page.tsx", "src/app/housing/layout.tsx"];
    const banned = ["FilterForm", "ProfileStorage", "HousingSectionNav", "EligibilityBadge", "내 조건", "/admin"];
    for (const rel of files) {
      const source = fs.readFileSync(path.join(root, rel), "utf8");
      for (const token of banned) {
        expect(source, `${rel} ${token}`).not.toContain(token);
      }
    }
  });

  it("공개 카탈로그가 공유 푸터를 안 쓰면 실패", () => {
    const catalog = fs.readFileSync(path.join(root, "src/common/presentation/public-catalog.tsx"), "utf8");
    const home = fs.readFileSync(path.join(root, "src/app/page.tsx"), "utf8");
    const housingLayout = fs.readFileSync(path.join(root, "src/app/housing/layout.tsx"), "utf8");
    expect(catalog).toContain("CATALOG_SITE_FOOTER");
    expect(home).toContain("CATALOG_SITE_FOOTER");
    expect(housingLayout).not.toContain("site-footer");
  });

  it("목록 href 에 page.tsx 가 없으면 실패", () => {
    for (const section of SECTIONS) {
      const page = path.join(root, "src", "app", section.href.replace(/^\//, ""), "page.tsx");
      expect(fs.existsSync(page), section.href).toBe(true);
    }
  });

  it("없는 상세 id 의 not-found.tsx 가 없으면 실패", () => {
    const files = [
      "src/app/housing/notices/[id]/not-found.tsx",
      "src/app/benefits/programs/[id]/not-found.tsx",
      "src/app/finance/schemes/[id]/not-found.tsx",
      "src/app/jobs/postings/[id]/not-found.tsx",
      "src/app/living/guides/[id]/not-found.tsx",
    ];
    for (const rel of files) {
      expect(fs.existsSync(path.join(root, rel)), rel).toBe(true);
    }
  });

  it("생활 상세가 기관 첫 화면 URL 을 그대로 노출하면 실패", () => {
    const detail = fs.readFileSync(path.join(root, "src/app/living/guides/[id]/page.tsx"), "utf8");
    expect(detail).toContain("displayCatalogUrl");
  });

  it("임대주택 상세가 같은 출처를 두 번 보여 주면 실패", () => {
    const detail = fs.readFileSync(path.join(root, "src/app/housing/notices/[id]/page.tsx"), "utf8");
    expect(detail).toContain("new Set");
  });

  it("임대주택 공개 페이지가 기능 플래그를 안 보면 실패", () => {
    const list = fs.readFileSync(path.join(root, "src/app/housing/page.tsx"), "utf8");
    const detail = fs.readFileSync(path.join(root, "src/app/housing/notices/[id]/page.tsx"), "utf8");
    const layout = fs.readFileSync(path.join(root, "src/app/layout.tsx"), "utf8");
    const home = fs.readFileSync(path.join(root, "src/app/page.tsx"), "utf8");
    expect(list).toContain('isEnabled("housing")');
    expect(detail).toContain('isEnabled("housing")');
    expect(layout).toContain("enabledSections");
    expect(home).toContain("enabledSections");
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
