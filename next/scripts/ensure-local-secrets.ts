/**
 * 개발 서버가 쓰기 전에 .env.local 의 빠진 비밀값을 채운다.
 * 값은 로그에 남기지 않는다. 이미 안전한 값은 그대로 둔다.
 *   tsx scripts/ensure-local-secrets.ts
 */
import fs from "node:fs";
import path from "node:path";
import { randomBytes } from "node:crypto";
import { RETIRED_DEV_JWT_SECRET, MIN_SECRET_LENGTH } from "@/common/infrastructure/config/auth-config";
import { MIN_OPERATOR_TOKEN_LENGTH } from "@/common/presentation/api/operator";
import { RETIRED_DEV_ADMIN_PASSWORD } from "@/features/admin/domain/password";

const FILE = path.resolve(process.cwd(), ".env.local");

interface SecretRule {
  key: string; // 환경 변수 이름
  valid(value: string): boolean; // 이 값이면 다시 만들지 않는다
}

const RULES: SecretRule[] = [
  {
    key: "JWT_SECRET",
    valid: (value) => value.length >= MIN_SECRET_LENGTH && value !== RETIRED_DEV_JWT_SECRET,
  },
  {
    key: "OPERATOR_TOKEN",
    valid: (value) => value.length >= MIN_OPERATOR_TOKEN_LENGTH,
  },
  {
    key: "ADMIN_BOOTSTRAP_PASSWORD",
    valid: (value) => value.length >= 6 && value !== RETIRED_DEV_ADMIN_PASSWORD,
  },
];

function unquote(value: string): string {
  const trimmed = value.trim();
  if (
    (trimmed.startsWith('"') && trimmed.endsWith('"')) ||
    (trimmed.startsWith("'") && trimmed.endsWith("'"))
  ) {
    return trimmed.slice(1, -1);
  }
  return trimmed;
}

/** 없거나 폐기된 비밀값만 바꾼 .env 본문. */
export function patchEnvText(text: string, create: (key: string) => string): { text: string; changed: string[] } {
  const lines = text.length === 0 ? [] : text.split(/\r?\n/);
  const changed: string[] = [];
  for (const rule of RULES) {
    const hits = lines
      .map((line, index) => ({ line, index }))
      .filter(({ line }) => {
        const trimmed = line.trim();
        return trimmed.startsWith(`${rule.key}=`) && !trimmed.startsWith("#");
      });
    const current = hits.length > 0 ? unquote(hits[0]!.line.slice(hits[0]!.line.indexOf("=") + 1)) : "";
    if (current && rule.valid(current)) continue;
    const value = create(rule.key);
    if (!rule.valid(value)) throw new Error(`${rule.key} 생성값이 조건을 통과하지 않습니다.`);
    const rendered = `${rule.key}=${value}`;
    if (hits.length === 0) {
      if (lines.length > 0 && lines[lines.length - 1] !== "") lines.push("");
      lines.push(rendered);
    } else {
      for (const hit of hits) lines[hit.index] = rendered;
    }
    changed.push(rule.key);
  }
  let next = lines.join("\n");
  if (next.length > 0 && !next.endsWith("\n")) next += "\n";
  return { text: next, changed };
}

function main(): void {
  const existing = fs.existsSync(FILE) ? fs.readFileSync(FILE, "utf8") : "";
  const { text, changed } = patchEnvText(existing, () => randomBytes(32).toString("base64url"));
  if (changed.length === 0) return;
  fs.writeFileSync(FILE, text, "utf8");
  console.log(`로컬 비밀값을 .env.local 에 넣었습니다: ${changed.join(", ")}`);
}

if (process.argv[1]?.includes("ensure-local-secrets")) main();
