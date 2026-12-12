"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import {
  MANUAL_COLLECT_TARGETS,
  type CollectSourceLine,
  type ManualCollectTarget,
} from "../admin-manual-collect";

interface SyncBody {
  results?: Array<{ source: string; status: string; inserted: number; updated: number; error?: string }>; // 결과 목록
  error?: { message?: string }; // 통합 오류
}

function summarize(data: SyncBody, statusText: string, ok: boolean): string {
  if (!ok || data.error) return `실패: ${data.error?.message ?? statusText}`;
  const rows = data.results ?? [];
  if (rows.length === 0) return "완료 (가져온 소스 없음)";
  return rows
    .map((row) => {
      if (row.status === "success") return `${row.source}: 신규 ${row.inserted}, 갱신 ${row.updated}`;
      return `${row.source}: ${row.status}${row.error ? ` — ${row.error}` : ""}`;
    })
    .join(" / ");
}

async function postCollect(target: ManualCollectTarget): Promise<string> {
  const res = await fetch(target.apiPath, { method: "POST", credentials: "include" });
  const data = (await res.json()) as SyncBody;
  return summarize(data, res.statusText, res.ok);
}

/** 최고 관리자가 섹션별·전체 수집 API 를 호출하는 버튼. */
export function AdminManualCollectPanel(props: { sourceLines: Record<string, CollectSourceLine[]> }) {
  const router = useRouter();
  const [busy, setBusy] = useState<string | null>(null);
  const [messages, setMessages] = useState<Record<string, string>>({});

  async function runOne(target: ManualCollectTarget) {
    setBusy(target.id);
    setMessages((prev) => ({ ...prev, [target.id]: "" }));
    try {
      const message = await postCollect(target);
      setMessages((prev) => ({ ...prev, [target.id]: message }));
      router.refresh();
    } catch (e) {
      setMessages((prev) => ({ ...prev, [target.id]: `실패: ${e instanceof Error ? e.message : String(e)}` }));
    } finally {
      setBusy(null);
    }
  }

  async function runAll() {
    setBusy("all");
    const next: Record<string, string> = {};
    for (const target of MANUAL_COLLECT_TARGETS) {
      try {
        next[target.id] = await postCollect(target);
      } catch (e) {
        next[target.id] = `실패: ${e instanceof Error ? e.message : String(e)}`;
      }
      setMessages({ ...next });
    }
    setBusy(null);
    router.refresh();
  }

  const locked = busy !== null;

  return (
    <div className="admin-collect">
      <div className="btn-container">
        <button type="button" className="btn primary" onClick={runAll} disabled={locked}>
          {busy === "all" ? "모두 가져오는 중…" : "다섯 섹션 모두 가져오기"}
        </button>
      </div>
      <p className="hint">한 섹션이 끝나야 다음 섹션을 가져옵니다. 공공데이터 키가 없으면 그 소스만 건너뜁니다.</p>
      <ul className="admin-collect__list">
        {MANUAL_COLLECT_TARGETS.map((target) => (
          <li key={target.id} className="admin-collect__row">
            <div>
              <p className="admin-collect__label">{target.label}</p>
              {(props.sourceLines[target.id] ?? []).length === 0 ? (
                <p className="hint">아직 수집 이력이 없습니다.</p>
              ) : (
                (props.sourceLines[target.id] ?? []).map((line) => (
                  <p key={line.source} className="hint">
                    {line.label} · {line.line}
                  </p>
                ))
              )}
              {messages[target.id] ? <p className="hint">{messages[target.id]}</p> : null}
            </div>
            <div className="btn-container">
              <button type="button" className="btn primary" onClick={() => runOne(target)} disabled={locked}>
                {busy === target.id ? "가져오는 중…" : "지금 가져오기"}
              </button>
            </div>
          </li>
        ))}
      </ul>
    </div>
  );
}
