"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import { safeAdminNextPath } from "../admin-login-next";
import { ADMIN_API_LOGIN } from "../routes";

/** 관리자 로그인 폼. 성공하면 nextPath 로 이동한다. */
export function AdminLoginForm(props: { nextPath: string }) {
  const router = useRouter();
  const [loginId, setLoginId] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const res = await fetch(ADMIN_API_LOGIN, {
        method: "POST",
        credentials: "include",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ loginId, password }),
      });
      const data = (await res.json()) as { error?: { message?: string } };
      if (!res.ok) {
        setError(data.error?.message ?? "로그인하지 못했습니다.");
        return;
      }
      router.push(safeAdminNextPath(props.nextPath));
      router.refresh();
    } catch {
      setError("로그인하지 못했습니다.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <form className="admin-login-form" onSubmit={submit}>
      <label className="field">
        <span>아이디</span>
        <input
          type="text"
          name="loginId"
          autoComplete="username"
          suppressHydrationWarning
          value={loginId}
          onChange={(e) => setLoginId(e.target.value)}
        />
      </label>
      <label className="field">
        <span>비밀번호</span>
        <input
          type="password"
          name="password"
          autoComplete="current-password"
          suppressHydrationWarning
          value={password}
          onChange={(e) => setPassword(e.target.value)}
        />
      </label>
      {error && <p className="hint" style={{ color: "var(--danger)" }}>{error}</p>}
      <button type="submit" className="btn primary" disabled={busy}>
        {busy ? "확인 중…" : "로그인"}
      </button>
    </form>
  );
}