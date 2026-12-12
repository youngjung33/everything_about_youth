import Link from "next/link";
import { CATALOG_SITE_FOOTER } from "@/common/presentation/service-copy";
import { enabledSections } from "./enabled-sections";

/** 요청마다 최신 기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 사이트 루트·섹션 카드 목록. 꺼진 섹션 카드는 그리지 않는다. */
export default async function HomePage() {
  const sections = await enabledSections();
  return (
    <>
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
      <footer className="site-footer">{CATALOG_SITE_FOOTER}</footer>
    </>
  );
}
