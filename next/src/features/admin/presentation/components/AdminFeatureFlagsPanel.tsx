"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import { ADMIN_API_FEATURES } from "../routes";
import type { FeatureFlagRow } from "../admin-feature-flags";

/** 최고 관리자가 서비스 켜짐 값을 저장소에 쓰는 버튼. */
export function AdminFeatureFlagsPanel(props: { rows: FeatureFlagRow[] }) {
  const router = useRouter();
  const [busy, setBusy] = useState<string | null>(null);
  const [message, setMessage] = useState<string | null>(null);

  async function send(id: string, body: { id: string; enabled?: boolean; reset?: boolean }) {
    setBusy(id);
    setMessage(null);
    try {
      const res = await fetch(ADMIN_API_FEATURES, {
        method: "POST",
        credentials: "include",
        headers: { "content-type": "application/json" },
        body: JSON.stringify(body),
      });
      const data = (await res.json()) as { error?: { message?: string } };
      if (!res.ok) {
        setMessage(data.error?.message ?? "저장하지 못했습니다.");
        return;
      }
      router.refresh();
    } catch {
      setMessage("저장하지 못했습니다.");
    } finally {
      setBusy(null);
    }
  }

  return (
    <div className="admin-collect">
      {message ? <p className="hint">{message}</p> : null}
      <ul className="admin-collect__list">
        {props.rows.map((row) => {
          const locked = busy !== null;
          const state = row.enabled ? "켜짐" : "꺼짐";
          const origin = row.overridden ? "운영자 설정" : "기본값";
          return (
            <li key={row.id} className="admin-collect__row">
              <div>
                <p className="admin-collect__label">{row.label}</p>
                <p className="hint">
                  {state} · {origin}
                  {row.overridden ? ` (기본값 ${row.defaultEnabled ? "켜짐" : "꺼짐"})` : ""}
                </p>
              </div>
              <div className="btn-container">
                <button
                  type="button"
                  className="btn primary"
                  disabled={locked || row.enabled}
                  onClick={() => send(row.id, { id: row.id, enabled: true })}
                >
                  {busy === row.id ? "저장 중…" : "켜기"}
                </button>
                <button
                  type="button"
                  className="btn"
                  disabled={locked || !row.enabled}
                  onClick={() => send(row.id, { id: row.id, enabled: false })}
                >
                  끄기
                </button>
                <button
                  type="button"
                  className="btn"
                  disabled={locked || !row.overridden}
                  onClick={() => send(row.id, { id: row.id, reset: true })}
                >
                  기본값
                </button>
              </div>
            </li>
          );
        })}
      </ul>
    </div>
  );
}
