import { parseIsoDate, type IsoDate } from "@/common/domain/date";
import { parseHousingType, parseSupplyType, refineSupplyType, type HousingType } from "@/features/housing/domain/enums";
import type { NoticeDraft } from "@/features/housing/domain/notice";
import { resolveSidos } from "@/common/domain/region";
import { str, type Json } from "@/common/infrastructure/http/mapping";

/** LH 응답을 공고로 바꿀 때 쓰는 값. */
export interface LhMapContext {
  fetchedAt: string; // 수집 시각
  /** 오늘(KST). 공식 마감 여부는 날짜를 덮지 않는다. */
  today: IsoDate; // 오늘(KST). 공식 마감 여부는 날짜를 덮지 않는다
}

const LH_APPLY_URL = "https://apply.lh.or.kr";

const NON_HOUSING_TYPES = /어린이집|상가|토지(?!임대부)|점포|주차/;
/** 주택이 아닌 상위 공고유형코드: 01 토지, 22 상가 */
const NON_HOUSING_CODES = new Set(["01", "22"]);
/** 공공분양으로 보는 상위 공고유형코드: 54 이익공유형, 55 지분적립형 */
const SHARED_SALE_CODES = new Set(["54", "55"]);

function buildLhEligibilityExcerpt(input: {
  item: Json; // LH 상세 응답 한 건
  status: string; // 공고 상태 문구
  typeName: string; // 하위 공급유형 이름
  upperName: string; // 상위 공급유형 이름
  posted: IsoDate | null; // 공고일
  end: IsoDate | null; // 접수 마감일
  title: string; // 공고 제목
}): string | null {
  const parts: string[] = [];
  if (input.status) parts.push(`공고 상태: ${input.status}`);
  const supply = [input.upperName, input.typeName].filter(Boolean).join(" · ");
  if (supply) parts.push(`공급유형: ${supply}`);
  if (input.posted) parts.push(`공고일: ${input.posted}`);
  if (input.end) parts.push(`접수 마감: ${input.end}`);
  const extra = str(input.item, "PAN_CN", "PAN_CNT", "PAN_DTL");
  if (extra) parts.push(extra.length > 400 ? `${extra.slice(0, 397)}…` : extra);
  parts.push(`「${input.title}」 — 세부 자격·순위·서류는 LH 공고문에서 확인하세요.`);
  return parts.join("\n");
}

/** 응답에 PAN_ID 가 없을 때 공고상세URL(`...PAN_ID:0000059133,...`)에서 꺼낸다. */
function panIdFromUrl(url: string | null): string | null {
  return url?.match(/PAN_ID[:=]([0-9A-Za-z]+)/)?.[1] ?? null;
}

function titleAnnouncementDate(title: string): IsoDate | null {
  const m = title.match(/(?:모집)?공고일\s*[:：]?\s*(\d{4}\s*[.\-/년]\s*\d{1,2}\s*[.\-/월]\s*\d{1,2}|\d{8})/);
  return m ? parseIsoDate(m[1]) : null;
}

/** 마감일보다 늦은 조회 시작일은 공고일로 쓰지 않는다. */
function lhAnnouncementDate(item: Json, title: string, end: IsoDate | null): IsoDate | null {
  const candidates = [parseIsoDate(str(item, "PAN_DT")), titleAnnouncementDate(title), parseIsoDate(str(item, "PAN_NT_ST_DT"))];
  for (const date of candidates) {
    if (date && (!end || date <= end)) return date;
  }
  return null;
}

/**
 * LH 분양임대공고문 조회 서비스(lhLeaseNoticeInfo1) 목록 항목 → NoticeDraft.
 * 목록 API 는 단지/면적/금액 정보가 없으므로 complexes 는 비운다.
 */
export function mapLhItem(item: Json, ctx: LhMapContext): NoticeDraft | null {
  const panId = str(item, "PAN_ID") ?? panIdFromUrl(str(item, "DTL_URL"));
  const title = str(item, "PAN_NM");
  if (!panId || !title) return null;

  const typeName = str(item, "AIS_TP_CD_NM") ?? "";
  const upperName = str(item, "UPP_AIS_TP_NM") ?? "";
  // 주택이 아닌 공고(어린이집·상가·토지 등)는 제외
  const upperCode = str(item, "UPP_AIS_TP_CD") ?? "";
  if (NON_HOUSING_CODES.has(upperCode) || NON_HOUSING_TYPES.test(`${typeName} ${upperName}`)) return null;
  let supplyType = parseSupplyType(typeName);
  if (supplyType === "other") supplyType = parseSupplyType(`${typeName} ${title}`);
  // LH 의 '분양주택'은 공공분양이다 (parseSupplyType 은 일반 '분양'을 민간분양으로 해석)
  if (supplyType === "private_sale" && /분양/.test(upperName + typeName)) supplyType = "public_sale";
  if (SHARED_SALE_CODES.has(upperCode) || /이익공유|지분적립/.test(upperName + typeName)) supplyType = "public_sale";
  supplyType = refineSupplyType(supplyType, title);

  const housing = parseHousingType(`${typeName} ${title}`);
  const housingTypes: HousingType[] = housing === "other" ? [] : [housing];

  const sidos = resolveSidos(str(item, "CNP_CD_NM"), title);
  const end = parseIsoDate(str(item, "CLSG_DT"));

  // 상태가 이미 마감/당첨자발표이면 공식 마감일을 유지한 채 마감으로 표시한다.
  const status = str(item, "PAN_SS") ?? "";
  const receptionClosed = /마감|발표/.test(status);
  const posted = lhAnnouncementDate(item, title, end);

  return {
    title,
    organization: "한국토지주택공사",
    supplyType,
    housingTypes,
    regions: sidos.map((sido) => ({ sido, sigungu: null })),
    applicationStart: null,
    applicationEnd: end,
    receptionClosed,
    announcementDate: posted,
    winnerAnnouncementDate: null,
    totalHouseholds: null,
    eligibilityText: buildLhEligibilityExcerpt({ item, status, typeName, upperName, posted, end, title }),
    url: str(item, "DTL_URL") ?? LH_APPLY_URL,
    complexes: [],
    sources: [{ source: "lh", externalId: panId, url: str(item, "DTL_URL"), raw: item, fetchedAt: ctx.fetchedAt }],
  };
}
