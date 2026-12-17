import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { RETIRED_DEV_JWT_SECRET } from "@/common/infrastructure/config/auth-config";
import { patchEnvText } from "../../scripts/ensure-local-secrets";

const GOOD_JWT = "x".repeat(40);
const GOOD_OPERATOR = "operator-token-for-tests-0123456789";
const GOOD_ADMIN = "bootstrap-pass";

describe("patchEnvText", () => {
  it("폐기된 비밀값을 그대로 두면 실패한다", () => {
    const { text, changed } = patchEnvText(
      `DATA_GO_KR_SERVICE_KEY=keep\nJWT_SECRET=${RETIRED_DEV_JWT_SECRET}\nADMIN_BOOTSTRAP_PASSWORD=123456\n`,
      (key) => (key === "OPERATOR_TOKEN" ? GOOD_OPERATOR : key === "JWT_SECRET" ? GOOD_JWT : GOOD_ADMIN),
    );
    expect(changed).toEqual(["JWT_SECRET", "OPERATOR_TOKEN", "ADMIN_BOOTSTRAP_PASSWORD"]);
    expect(text).toContain("DATA_GO_KR_SERVICE_KEY=keep");
    expect(text).not.toContain(RETIRED_DEV_JWT_SECRET);
    expect(text).not.toContain("ADMIN_BOOTSTRAP_PASSWORD=123456");
    expect(text).toContain(`JWT_SECRET=${GOOD_JWT}`);
    expect(text).toContain(`OPERATOR_TOKEN=${GOOD_OPERATOR}`);
  });

  it("이미 안전한 값은 바꾸지 않는다", () => {
    const source = `JWT_SECRET=${GOOD_JWT}\nOPERATOR_TOKEN=${GOOD_OPERATOR}\nADMIN_BOOTSTRAP_PASSWORD=${GOOD_ADMIN}\n`;
    const { text, changed } = patchEnvText(source, () => "should-not-be-used-should-not-be-used");
    expect(changed).toEqual([]);
    expect(text).toBe(source);
  });

  it("dev 스크립트는 루프백만 연다", () => {
    const pkg = readFileSync(path.resolve(process.cwd(), "package.json"), "utf8");
    expect(pkg).toContain("next dev --hostname 127.0.0.1");
  });
});
