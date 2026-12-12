import type { Metadata } from "next";
import type { ReactNode } from "react";

/** 브라우저 탭 제목·설명(Next Metadata). */
export const metadata: Metadata = {
  title: "청년 혜택·정책 | 청년의 모든 것",
  description: "주거·생활비·취업 연계 공공 지원을 모아 봅니다.",
};

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 청년 혜택 섹션 공통 레이아웃·메타. */
export default function BenefitsLayout({ children }: { children: ReactNode }) {
  return children;
}
