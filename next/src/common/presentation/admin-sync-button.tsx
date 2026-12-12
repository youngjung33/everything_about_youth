"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";

/** 동기화 API 응답 형태 */
interface SyncResponse {
  results?: Array<{ source: string; status: string; fetched: number; inserted: number; updated: number; error?: string }>; // 소스별 결과
  /** 통합 오류: { error: { code, message } } */
  error?: { code?: string; message?: string }; // 실패 코드·문구
}

/** 관리 화면에서 수동 수집 API 를 호출하는 버튼. 다섯 섹션이 같이 쓴다. */
export function AdminSyncButton(props: { apiPath: string; source?: string; label?: string }) {
  const router = useRouter();
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<string | null>(null);

  async function run() {
    setBusy(true);
    setMessage(null);
    try {
      const res = await fetch(`${props.apiPath}${props.source ? `?source=${props.source}` : ""}`, {
        method: "POST",
        credentials: "include",
      });
      const data = (await res.json()) as SyncResponse;
      if (!res.ok || data.error) {
        setMessage(`실패: ${data.error?.message ?? res.statusText}`);
      } else {
        setMessage(
          (data.results ?? [])
            .map((r) => `${r.source}: ${r.status}${r.status === "success" ? ` (신규 ${r.inserted}, 갱신 ${r.updated})` : r.error ? ` - ${r.error}` : ""}`)
            .join(" / "),
        );
        router.refresh();
      }
    } catch (e) {
      setMessage(`실패: ${e instanceof Error ? e.message : String(e)}`);
    } finally {
      setBusy(false);
    }
  }

  return (
    <span className="sync-inline">
      <button type="button" className="btn primary" onClick={run} disabled={busy}>
        {busy ? "수집 중…" : (props.label ?? "지금 수집")}
      </button>
      {message && <span className="hint">{message}</span>}
    </span>
  );
}
