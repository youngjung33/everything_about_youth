import type { Metadata } from "next";
import type { ReactNode } from "react";

/** 요청마다 최신 관리자 화면을 연다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 관리자 탭 제목·설명. */
export const metadata: Metadata = {
  title: "관리자 | 청년의 모든 것",
  description: "데이터 수집·관리자 계정",
};

/** /admin 하위 레이아웃 */
export default function AdminRootLayout({ children }: { children: ReactNode }) {
  return children;
}