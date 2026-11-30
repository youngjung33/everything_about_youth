import Link from "next/link";
import { enabledSections } from "./enabled-sections";

/** 사이트 루트·섹션 카드 목록. 꺼진 섹션 카드는 그리지 않는다. */
export default async function HomePage() {
  const sections = await enabledSections();
  return (
    <div className="detail">
      <h1>청년의 모든 것</h1>
      <p className="hint">한국 청년이 이용할 수 있는 정보를 섹션별로 모았습니다.</p>
      {sections.length === 0 ? (
        <p className="empty">지금 켜져 있는 서비스가 없습니다.</p>
      ) : (
        <div className="cards">
          {sections.map((s) => (
            <section key={s.id} className="card">
              <h2 className="card-title">
                <Link href={s.href}>{s.title}</Link>
              </h2>
              <p className="hint">{s.description}</p>
            </section>
          ))}
        </div>
      )}
    </div>
  );
}

