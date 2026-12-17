import { describe, expect, it } from "vitest";
import { loadAuthConfig } from "@/common/infrastructure/config/auth-config";
import { parseAdminSessionCookie, readAdminSessionCookie, signAdminSessionCookie } from "@/features/admin/presentation/admin-session-cookie";

describe("admin-session-cookie", () => {
  const auth = loadAuthConfig({ NODE_ENV: "test", JWT_SECRET: "x".repeat(40) });
  const secret = new TextEncoder().encode(auth.secret);
  const audience = `${auth.audience}-admin`;

  it("이름 앞뒤가 같은 쿠키를 세션으로 읽으면 실패한다", () => {
    expect(readAdminSessionCookie("xeay_admin_session=forged")).toBeNull();
    expect(readAdminSessionCookie("eay_admin_session_extra=forged")).toBeNull();
    expect(readAdminSessionCookie("xeay_admin_session=forged; eay_admin_session=")).toBeNull();
  });

  it("앞에 다른 쿠키가 있어도 정확한 이름만 읽는다", () => {
    expect(readAdminSessionCookie("theme=dark; eay_admin_session=real; next=1")).toBe("real");
  });

  it("깨진 JWT 는 null", async () => {
    expect(await parseAdminSessionCookie("not-a-jwt", secret, auth.issuer, audience)).toBeNull();
    expect(await parseAdminSessionCookie(undefined, secret, auth.issuer, audience)).toBeNull();
  });

  it("서명 후 파싱이 loginId·role·sid 를 복원한다", async () => {
    const exp = "2030-01-01T00:00:00.000Z";
    const token = await signAdminSessionCookie(
      { sid: "sid-abc", loginId: "ADMIN", role: "super" },
      secret,
      auth.issuer,
      audience,
      exp,
    );
    const payload = await parseAdminSessionCookie(token, secret, auth.issuer, audience);
    expect(payload).toEqual({ sid: "sid-abc", loginId: "ADMIN", role: "super" });
  });

  it("audience 가 다르면 null", async () => {
    const token = await signAdminSessionCookie(
      { sid: "s", loginId: "a", role: "viewer" },
      secret,
      auth.issuer,
      audience,
      "2030-01-01T00:00:00.000Z",
    );
    expect(await parseAdminSessionCookie(token, secret, auth.issuer, "wrong-audience")).toBeNull();
  });
});