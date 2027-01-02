import type { CategoryId } from "@/features/benefits/domain/enums";
import type { BenefitProgramDraft } from "@/features/benefits/domain/program";

/** 큐레이션 정책 한 줄. 모집 일정은 해마다 달라 날짜를 넣지 않는다. */
export interface CuratedCatalogEntry {
  slug: string; // 외부 id. 자격 규칙 키와 같다
  title: string; // 정책 제목
  organization: string; // 주관 기관
  categoryId: CategoryId; // 분류 id
  tags: string[]; // 태그
  summary: string; // 요약
  url: string; // 기관 안내 주소
}

/** 온통청년 키가 없을 때 쓰는 전국 단위 대표 정책. */
export const CURATED_CATALOG: CuratedCatalogEntry[] = [
  {
    slug: "national-employment-support",
    title: "국민취업지원제도(청년첫취업지원)",
    organization: "고용노동부",
    categoryId: "employment",
    tags: ["취업", "구직촉진수당"],
    summary:
      "구직자에게 취업지원서비스와 수당을 제공합니다. 15~34세 청년(병역 기간 가산 최대 37세)은 청년첫취업지원으로 취업 경험과 관계없이 참여할 수 있습니다. Ⅰ유형(중위소득 120% 이하, 가구 재산 5억원 이하)은 구직촉진수당 월 65만원을 최대 6개월 받고, Ⅱ유형은 소득·재산 요건이 없습니다. 예산 상황에 따라 선발되지 않을 수 있으며 고용24나 고용센터에서 신청합니다.",
    url: "https://www.work24.go.kr/ua/z/z/1300/selectEmssRqutIntro.do",
  },
  {
    slug: "youth-rent-support",
    title: "청년월세 지원",
    organization: "국토교통부",
    categoryId: "housing",
    tags: ["월세", "주거"],
    summary:
      "부모와 따로 사는 무주택 청년에게 월 최대 20만원의 월세를 최대 24개월 지원합니다. 2027년 기준 대상은 18~34세(군 복무 기간만큼 최대 37세), 청년가구 소득은 기준 중위소득 100% 이하입니다. 정해진 모집 기간에 복지로나 주민센터에서 신청하며, 일정과 세부 기준은 해당 연도 공고를 확인하세요.",
    url: "https://www.korea.kr/news/policyFocusView.do?newsId=148971987&pkgId=49500845",
  },
  {
    slug: "youth-tomorrow-savings",
    title: "청년내일저축계좌",
    organization: "보건복지부",
    categoryId: "finance",
    tags: ["저축", "자산형성"],
    summary:
      "기준 중위소득 50% 이하 가구의 일하는 청년(만 15~39세, 근로·사업소득 월 10만원 이상)이 매월 10만원 이상 저축하면 정부가 월 30만원을 적립합니다. 3년 유지, 근로 지속, 교육 이수, 자금사용계획서 제출 요건을 채우면 지급됩니다. 모집 기간에만 복지로나 주민센터에서 신청할 수 있습니다.",
    url: "https://www.mohw.go.kr/menu.es?mid=a10708020400",
  },
];

/** 큐레이션 표를 수집 초안으로 바꾼다. */
export function curatedDrafts(fetchedAt: string): BenefitProgramDraft[] {
  return CURATED_CATALOG.map((e) => ({
    title: e.title,
    organization: e.organization,
    categoryId: e.categoryId,
    tags: e.tags,
    regions: [],
    applicationStart: null,
    applicationEnd: null,
    announcementDate: null,
    summary: e.summary,
    url: e.url,
    sources: [{ source: "curated", externalId: e.slug, url: e.url, raw: e, fetchedAt }],
  }));
}
