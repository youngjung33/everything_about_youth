import type { Metadata } from "next";

/** 브라우저 탭 제목·설명(Next Metadata). */
export const metadata: Metadata = {
  title: "임대주택 | 청년의 모든 것",
  description: "한국 청년이 신청할 수 있는 임대·분양 공고를 한 곳에서 조회합니다.",
};

/** 요청마다 최신 데이터·기능 플래그를 반영한다(정적 캐시 없음). */
export const dynamic = "force-dynamic";

/** 임대주택 섹션 공통 레이아웃·메타. */
export default function HousingLayout({ children }: LayoutProps<"/housing">) {
  return children;
}
