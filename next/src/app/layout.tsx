import type { Metadata } from "next";
import Link from "next/link";
import { enabledSections } from "./enabled-sections";
import "./globals.css";

/** 요청마다 최신 기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 브라우저 탭 제목·설명(Next Metadata). */
export const metadata: Metadata = {
  title: "청년의 모든 것",
  description: "한국 청년이 이용할 수 있는 정보를 한 곳에서 모아봅니다.",
};

/** 전역 HTML 셸·상단 네비게이션. 꺼진 섹션 링크는 그리지 않는다. */
export default async function RootLayout({ children }: LayoutProps<"/">) {
  const sections = await enabledSections();
  return (
    <html lang="ko">
      <body>
        <header className="site-header">
          <div className="container header-inner">
            <Link href="/" className="brand">
              청년의 모든 것
            </Link>
            <nav>
              {sections.map((s) => (
                <Link key={s.id} href={s.href}>
                  {s.title}
                </Link>
              ))}
            </nav>
          </div>
        </header>
        <main className="container">{children}</main>
      </body>
    </html>
  );
}


