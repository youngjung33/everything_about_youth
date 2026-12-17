/**
 * Next 번들이 같은 클래스를 두 벌로 올려도, 이름과 reason 이 맞으면 그 오류로 본다.
 * `instanceof` 만 쓰면 로그인 실패가 500 으로 샌다.
 */
export function isAdminDomainError<T extends string>(
  error: unknown,
  name: string,
  reasons: readonly T[],
): error is Error & { reason: T } {
  if (!(error instanceof Error) || error.name !== name) return false;
  const reason = (error as { reason?: unknown }).reason;
  return typeof reason === "string" && (reasons as readonly string[]).includes(reason);
}

/** 로그인 실패(계정 없음·비밀번호 틀림·비활성). */
export class AdminAuthError extends Error {
  constructor(readonly reason: "invalid" | "disabled") {
    super(reason);
    this.name = "AdminAuthError";
  }
}

/** 세션 없음·만료·폐기 */
export class AdminSessionError extends Error {
  constructor(readonly reason: "missing" | "expired" | "revoked") {
    super(reason);
    this.name = "AdminSessionError";
  }
}

/** 계정 작업 거부 */
export class AdminAccountError extends Error {
  constructor(
    readonly reason: "exists" | "not_found" | "forbidden" | "weak_password" | "last_super" | "root_protected" | "permission_exceeds",
  ) {
    super(reason);
    this.name = "AdminAccountError";
  }
}