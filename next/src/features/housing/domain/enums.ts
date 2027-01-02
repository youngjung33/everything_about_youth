/** 공급유형 */
export const SUPPLY_TYPES = [
  "happy_housing", // 행복주택
  "youth_purchase_rental", // 청년매입임대
  "national_rental", // 국민임대
  "permanent_rental", // 영구임대
  "jeonse_rental", // 전세임대
  "integrated_public_rental", // 통합공공임대
  "long_term_jeonse", // 장기전세
  "purchase_rental", // 매입임대(일반)
  "public_rental", // 공공임대(10년·50년 등)
  "public_support_rental", // 공공지원민간임대
  "private_rental", // 민간임대
  "public_sale", // 공공분양
  "private_sale", // 민간분양
  "newlywed_hope_town", // 신혼희망타운
  "other",
] as const;
/** 공급유형 코드. */
export type SupplyType = (typeof SUPPLY_TYPES)[number]; // 공급유형 코드

/** 공급유형 한글 라벨 */
export const SUPPLY_TYPE_LABELS: Record<SupplyType, string> = {
  happy_housing: "행복주택",
  youth_purchase_rental: "청년매입임대",
  national_rental: "국민임대",
  permanent_rental: "영구임대",
  jeonse_rental: "전세임대",
  integrated_public_rental: "통합공공임대",
  long_term_jeonse: "장기전세",
  purchase_rental: "매입임대",
  public_rental: "공공임대(10·50년)",
  public_support_rental: "공공지원민간임대",
  private_rental: "민간임대",
  public_sale: "공공분양",
  private_sale: "민간분양",
  newlywed_hope_town: "신혼희망타운",
  other: "기타",
};

/** 주택유형 */
export const HOUSING_TYPES = [
  "apartment", // 아파트
  "officetel", // 오피스텔
  "multi_family", // 다세대·다가구·연립
  "urban_living", // 도시형생활주택·원룸
  "other",
] as const;
/** 주택유형 코드. */
export type HousingType = (typeof HOUSING_TYPES)[number]; // 주택유형 코드

/** 주택유형 한글 라벨 */
export const HOUSING_TYPE_LABELS: Record<HousingType, string> = {
  apartment: "아파트",
  officetel: "오피스텔",
  multi_family: "다세대·연립",
  urban_living: "도시형·원룸",
  other: "기타",
};

/** 접수 상태 코드 */
export const NOTICE_STATUSES = ["upcoming", "open", "closed"] as const;
/** 접수 상태 코드. */
export type NoticeStatus = (typeof NOTICE_STATUSES)[number]; // 접수 상태

/** 접수 상태 한글 라벨 */
export const NOTICE_STATUS_LABELS: Record<NoticeStatus, string> = {
  upcoming: "접수예정",
  open: "접수중",
  closed: "마감",
};

/** 데이터 소스 식별자 */
export const SOURCE_IDS = ["lh", "myhome", "applyhome", "sh", "gh", "ih", "demo"] as const;
/** 수집 소스 id. */
export type SourceId = (typeof SOURCE_IDS)[number]; // 수집 소스

/** 데이터 소스 표시명 */
export const SOURCE_LABELS: Record<SourceId, string> = {
  lh: "LH 분양임대공고",
  myhome: "마이홈포털",
  applyhome: "청약홈",
  sh: "SH서울주택도시공사",
  gh: "GH경기주택도시공사",
  ih: "iH인천도시공사",
  demo: "데모 데이터",
};

const normalizeText = (v: string) => v.replace(/\s+/g, "");

/** 제목에 함께 있으면 청년 전용 공급으로 보지 않는 대상 계층 */
const OTHER_TARGET_GROUPS = /신혼|고령|다자녀|일반/;

/** 청년만 대상으로 하는 문구이면 true. ('기숙사형 청년주택', '청년형' 포함) */
export function isYouthOnlyTitle(text: string | null | undefined): boolean {
  const t = normalizeText(text ?? "");
  return t.includes("청년") && !OTHER_TARGET_GROUPS.test(t);
}

/**
 * 분류명으로 정한 공급유형을 제목으로 보정한다. (Flutter 와 같은 규칙)
 * 매입임대·기타이고 제목이 청년 전용이면 청년매입임대, 다른 계층이 섞인 청년매입임대는 매입임대로 둔다.
 */
export function refineSupplyType(type: SupplyType, title: string | null | undefined): SupplyType {
  const t = normalizeText(title ?? "");
  if (type === "youth_purchase_rental") return t.includes("청년") && OTHER_TARGET_GROUPS.test(t) ? "purchase_rental" : type;
  if ((type === "purchase_rental" || type === "other") && isYouthOnlyTitle(t)) return "youth_purchase_rental";
  return type;
}

/** 출처 분류명을 먼저 보고, 모르면 제목으로 정한 뒤 청년 규칙으로 보정한다. */
export function resolveSupplyType(category: string | null | undefined, title: string | null | undefined): SupplyType {
  const fromCategory = parseSupplyType(category);
  return refineSupplyType(fromCategory === "other" ? parseSupplyType(title) : fromCategory, title);
}

/** 공급유형 텍스트 → SupplyType */
export function parseSupplyType(text: string | null | undefined): SupplyType {
  const t = normalizeText(text ?? "");
  if (!t) return "other";
  // 신혼희망타운 안의 행복주택은 행복주택으로 본다.
  if (t.includes("행복주택")) return "happy_housing";
  if (t.includes("신혼희망타운")) return "newlywed_hope_town";
  if (t.includes("매입") && isYouthOnlyTitle(t)) return "youth_purchase_rental";
  if (t.includes("통합공공임대")) return "integrated_public_rental";
  if (t.includes("장기전세")) return "long_term_jeonse";
  if (t.includes("매입임대") || t.includes("다가구매입")) return "purchase_rental";
  if (t.includes("전세임대")) return "jeonse_rental";
  if (t.includes("국민임대")) return "national_rental";
  if (t.includes("영구임대")) return "permanent_rental";
  if (t.includes("공공임대") || /(10|50)년임대/.test(t) || /공임\d+년/.test(t)) return "public_rental";
  if (t.includes("공공지원")) return "public_support_rental";
  if (t.includes("민간임대") || t.includes("민간사전")) return "private_rental";
  if (t.includes("공공분양") || t.includes("분양전환")) return "public_sale";
  if (t.includes("분양")) return "private_sale";
  return "other";
}

/** 주택유형 텍스트 → HousingType */
export function parseHousingType(text: string | null | undefined): HousingType {
  const t = normalizeText(text ?? "");
  if (!t) return "other";
  if (t.includes("오피스텔")) return "officetel";
  if (t.includes("아파트")) return "apartment";
  if (t.includes("도시형") || t.includes("원룸") || t.includes("생활숙박") || t.includes("생활주택"))
    return "urban_living";
  if (t.includes("다세대") || t.includes("다가구") || t.includes("연립") || t.includes("빌라") || t.includes("매입"))
    return "multi_family";
  return "other";
}
