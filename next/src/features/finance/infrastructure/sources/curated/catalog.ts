import type { IsoDate } from "@/common/domain/date";
import type { ProductTypeId } from "@/features/finance/domain/enums";
import type { FinanceSchemeDraft } from "@/features/finance/domain/scheme";

/** 큐레이션 목록 한 줄. */
export interface CuratedCatalogEntry {
  slug: string; // 경로용 이름
  title: string; // 대표 항목 제목
  organization: string; // 운영·주관 기관
  productTypeId: ProductTypeId; // 제도 유형 id
  tags: string[]; // 태그 필터
  summary: string; // 요약
  url: string; // 기관 안내 주소. 없으면 null
  applicationStart?: IsoDate | null; // 알려진 접수 시작. 없으면 상시
  applicationEnd?: IsoDate | null; // 알려진 접수 마감. 없으면 상시
  notStanding?: boolean; // 날짜가 없어도 상시 신청이 아닌 항목(한시 지원·연말정산)
}

/** 접수 기간. 마감만 있거나 마감이 시작보다 이르면 거절한다. */
export function curatedApplicationWindow(entry: {
  applicationStart?: IsoDate | null;
  applicationEnd?: IsoDate | null;
}): { applicationStart: IsoDate | null; applicationEnd: IsoDate | null } {
  const applicationStart = entry.applicationStart ?? null;
  const applicationEnd = entry.applicationEnd ?? null;
  if (applicationEnd && !applicationStart) {
    throw new Error("접수 마감만 있고 시작이 없습니다.");
  }
  if (applicationStart && applicationEnd && applicationEnd < applicationStart) {
    throw new Error("접수 마감이 시작보다 이릅니다.");
  }
  return { applicationStart, applicationEnd };
}

/** 큐레이션 catalog — sync `curated` 소스 단일 출처 */
export const CURATED_CATALOG: CuratedCatalogEntry[] = [
  {
    slug: "hf-youth-jeonse",
    title: "청년전용 버팀목전세자금",
    organization: "주택도시기금",
    productTypeId: "jeonse_loan",
    tags: ["전세", "청년", "버팀목"],
    summary:
      "만 19~34세 무주택 청년 세대주(예비 세대주 포함)를 위한 주택도시기금 전세자금 대출입니다. 부부합산 연소득 5,000만원(신혼가구 7,500만원) 이하, 순자산 3.74억원 이하(2027년 기준)가 대상이며, 기금e든든 또는 수탁은행에서 신청합니다.",
    url: "https://nhuf.molit.go.kr/FP/FP05/FP0502/FP05020301.jsp",
  },
  {
    slug: "butimok-loan",
    title: "버팀목 전세자금대출",
    organization: "주택도시기금",
    productTypeId: "jeonse_loan",
    tags: ["전세", "버팀목"],
    summary:
      "성년 무주택 세대주를 위한 주택도시기금 전세자금 대출입니다. 부부합산 연소득 5,000만원 이하(2자녀 이상 등 6,000만원, 신혼부부 7,500만원), 순자산 3.74억원 이하(2027년 기준)가 대상이며, 대출 한도는 지역과 가구 유형에 따라 다릅니다.",
    url: "https://nhuf.molit.go.kr/FP/FP05/FP0502/FP05020101.jsp",
  },
  {
    slug: "hug-deposit-loan",
    title: "전세보증금 반환보증·임대보증금 대출",
    organization: "주택도시보증공사",
    productTypeId: "lease_deposit",
    tags: ["보증금", "HUG"],
    summary:
      "전세 계약 종료 시 보증금 반환을 돕는 HUG 보증과, 전세·월세 보증금 마련을 위한 대출·보증 상품 안내입니다. 임차인·임대인 요건, 보증 한도, 수수료를 상품별로 확인해야 합니다.",
    url: "https://www.khug.or.kr/hug/web/ig/dr/igdr000001.jsp",
  },
  {
    slug: "cheongyak-savings",
    title: "주택청약종합저축",
    organization: "청약홈",
    productTypeId: "housing_savings",
    tags: ["청약", "저축"],
    summary:
      "주택 청약을 위해 가입하는 주택청약종합저축입니다. 청약저축은 2015-09-01부터 신규 가입이 중단되었고, 가입 자격·납입 방식·청약 순위는 청약홈 안내를 기준으로 확인합니다.",
    url: "https://www.applyhome.co.kr/ar/ara/selectSubscrptIntroBnkbView.do",
  },
  {
    slug: "youth-cheongyak",
    title: "청년 주택드림 청약통장",
    organization: "주택도시기금",
    productTypeId: "housing_savings",
    tags: ["청년", "청약통장"],
    summary:
      "만 19~34세(병역 기간 최대 6년 차감) 무주택자 중 연소득 7,000만원 이하인 청년이 가입하는 청약통장입니다. 주택청약종합저축의 청약 기능과 소득공제에 더해 우대금리·비과세 혜택이 있습니다. 2024-02-21부터 가입할 수 있습니다.",
    url: "https://nhuf.molit.go.kr/FP/FP07/FP0701/FP07010301.jsp",
    applicationStart: "2024-02-21",
  },
  {
    slug: "local-jeonse-support",
    title: "지자체 청년 전·월세 지원(대표)",
    organization: "지방자치단체",
    productTypeId: "lease_deposit",
    tags: ["월세", "전세", "지자체"],
    summary:
      "시·도·군·구에서 운영하는 청년 전·월세 한시 지원·대출 연계 사업을 묶어 안내합니다. 거주지(학교·직장·주민등록), 연령, 소득·학적 요건과 지원 금액·횟수는 지자체마다 다릅니다. 모집 기간이 정해진 사업이 많으니 거주지 관할 지자체 공고를 확인하세요.",
    url: "https://www.youthcenter.go.kr/youthPolicy/ythPlcyTotalSearch?query=%EC%9B%94%EC%84%B8",
    notStanding: true,
  },
  {
    slug: "income-tax-deduction",
    title: "주택청약저축 소득공제",
    organization: "국세청",
    productTypeId: "tax_benefit",
    tags: ["소득공제", "세금"],
    summary:
      "총급여 7천만원 이하인 무주택 세대주(2025년부터 배우자 포함) 근로자가 주택청약종합저축·청약저축에 낸 금액을 연 납입액 300만원 한도에서 40% 소득공제합니다. 연말정산 때 적용받으며, 다음 해 2월 말까지 가입 은행에 무주택확인서를 제출해야 합니다.",
    url: "https://www.nts.go.kr/nts/cm/cntnts/cntntsView.do?cntntsId=239022&mi=40610",
    notStanding: true,
  },
  {
    slug: "hf-guarantee",
    title: "주택금융 보증(주택담보대출·전세)",
    organization: "한국주택금융공사",
    productTypeId: "guarantee",
    tags: ["보증", "HF"],
    summary:
      "HF 보증을 통해 주택담보대출·전세자금대출 등을 이용하는 구조입니다. 보증 한도, 보증료, 연계 대출 금리는 차주 소득·담보·LTV에 따라 달라집니다.",
    url: "https://bank.hf.go.kr/",
  },
];

/** 큐레이션 표를 수집 초안으로 바꾼다. */
export function curatedDrafts(fetchedAt: string): FinanceSchemeDraft[] {
  return CURATED_CATALOG.map((e) => {
    const window = curatedApplicationWindow(e);
    const standing = window.applicationEnd === null && !e.notStanding;
    const summary = standing && !e.summary.includes("마감일은 없습니다")
      ? `${e.summary} 상시 신청이며 접수 마감일은 없습니다.`
      : e.summary;
    return {
      title: e.title,
      organization: e.organization,
      productTypeId: e.productTypeId,
      tags: e.tags,
      regions: [],
      applicationStart: window.applicationStart,
      applicationEnd: window.applicationEnd,
      announcementDate: window.applicationStart,
      summary,
      url: e.url,
      sources: [{ source: "curated", externalId: e.slug, url: e.url, raw: e, fetchedAt }],
    };
  });
}

