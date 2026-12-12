import type { Metadata } from "next";
import type { ReactNode } from "react";

/** 브라우저 탭 제목·설명(Next Metadata). */
export const metadata: Metadata = {
  title: "이사·생활 | 청년의 모든 것",
  description: "전입·임대차 등 절차 안내와 체크리스트를 모아 봅니다.",
};

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 이사·생활 섹션 공통 레이아웃·메타. */
export default function LivingLayout({ children }: { children: ReactNode }) {
  return children;
}
