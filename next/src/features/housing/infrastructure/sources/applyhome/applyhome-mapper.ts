import { orderDateRange, parseIsoDate, type IsoDate } from "@/common/domain/date";
import { parseHousingType, parseSupplyType, SUPPLY_TYPE_LABELS, type HousingType, type SupplyType } from "@/features/housing/domain/enums";
import type { Complex, NoticeDraft, UnitType } from "@/features/housing/domain/notice";
import { resolveRegionFromAddress, resolveSidos, type Region } from "@/common/domain/region";
import { manwonToWon, num, str, toNumber, type Json } from "@/common/infrastructure/http/mapping";

/** 청약홈 API 주택군 구분 */
export type ApplyhomeKind = "apt" | "urbty" | "remndr" | "pblPvtRent" | "opt";

/** 상세·모델 API 경로 쌍 */
export interface ApplyhomeEndpoint {
  kind: ApplyhomeKind; // 청약홈 주택군
  detail: string; // 분양 상세 조회 오퍼레이션
  model: string; // 주택형 조회 오퍼레이션
  /** 공공지원민간임대·임의공급은 모집공고일 필터가 YYYYMMDD 이다. */
  compactDate?: boolean; // 모집공고일 필터를 YYYYMMDD 로 보낼지
}

/** 청약홈 분양정보 조회 서비스(ApplyhomeInfoDetailSvc) 의 상세/주택형 오퍼레이션 쌍 */
export const APPLYHOME_ENDPOINTS: ApplyhomeEndpoint[] = [
  { kind: "apt", detail: "getAPTLttotPblancDetail", model: "getAPTLttotPblancMdl" },
  { kind: "urbty", detail: "getUrbtyOfctlLttotPblancDetail", model: "getUrbtyOfctlLttotPblancMdl" },
  { kind: "remndr", detail: "getRemndrLttotPblancDetail", model: "getRemndrLttotPblancMdl" },
  { kind: "pblPvtRent", detail: "getPblPvtRentLttotPblancDetail", model: "getPblPvtRentLttotPblancMdl", compactDate: true },
  { kind: "opt", detail: "getOPTLttotPblancDetail", model: "getOPTLttotPblancMdl", compactDate: true },
];

/** 매핑 시 공통 메타 */
export interface ApplyhomeMapContext {
  fetchedAt: string; // 수집 시각 ISO
}

/** 접수 관련 날짜 컬럼들에서 가장 이른 시작일 / 가장 늦은 종료일을 계산한다. (특별공급·1순위·2순위 등 포함) */
export function pickApplicationPeriod(item: Json): { start: IsoDate | null; end: IsoDate | null } {
  const starts: IsoDate[] = [];
  const ends: IsoDate[] = [];
  for (const [key, value] of Object.entries(item)) {
    // 잔여세대/오피스텔/공공지원민간임대는 SUBSCRPT_RCEPT_BGNDE/ENDDE 한 쌍으로 접수기간을 준다.
    const isReception =
      /^(RCEPT|SUBSCRPT_RCEPT|SPSPLY_RCEPT|GNRL_RNK|GNRL_RCEPT|SPSPLY)/.test(key) || key.includes("RCPT");
    if (!isReception) continue;
    const date = parseIsoDate(typeof value === "string" || typeof value === "number" ? value : null);
    if (!date) continue;
    if (/(BGNDE|RCPTDE)$/.test(key)) starts.push(date);
    else if (/ENDDE$/.test(key)) ends.push(date);
  }
  starts.sort();
  ends.sort();
  return orderDateRange(starts[0] ?? null, ends[ends.length - 1] ?? null);
}

function resolveSupplyType(kind: ApplyhomeKind, item: Json, title: string): SupplyType {
  const secd = str(item, "HOUSE_SECD_NM") ?? "";
  const dtl = str(item, "HOUSE_DTL_SECD_NM") ?? "";
  const rent = str(item, "RENT_SECD_NM") ?? "";
  const all = `${secd} ${dtl} ${title}`;

  if (/신혼희망타운/.test(all)) return "newlywed_hope_town";
  if (kind === "pblPvtRent") return "public_support_rental";
  if (/공공지원/.test(all)) return "public_support_rental";
  // HOUSE_SECD_NM 은 "도시형/오피스텔/생활숙박시설/민간임대" 묶음 이름이라 세부 구분을 본다.
  if (kind === "urbty" && /민간임대/.test(dtl || (secd.includes("/") ? "" : secd))) return "private_rental";
  if (/임대/.test(rent)) return "private_rental";
  const parsed = parseSupplyType(`${dtl}`);
  if (/국민/.test(dtl)) return "public_sale";
  if (parsed === "private_rental") return "private_rental";
  return "private_sale";
}

function buildApplyhomeEligibilityExcerpt(input: {
  item: Json; // 청약홈 상세 응답 한 건
  kind: ApplyhomeKind; // 청약홈 주택군
  title: string; // 공고 제목
  supplyLabel: string; // 공급유형 한글 라벨
  regionLabel: string | null; // 청약 지역 표시명
  start: IsoDate | null; // 접수 시작일
  end: IsoDate | null; // 접수 마감일
}): string | null {
  const parts: string[] = [];
  const house = [str(input.item, "HOUSE_SECD_NM"), str(input.item, "HOUSE_DTL_SECD_NM"), str(input.item, "RENT_SECD_NM")]
    .filter(Boolean)
    .join(" · ");
  if (house) parts.push(`주택 구분: ${house}`);
  if (input.supplyLabel) parts.push(`공급유형: ${input.supplyLabel}`);
  if (input.regionLabel) parts.push(`청약 지역: ${input.regionLabel}`);
  if (input.start && input.end) parts.push(`접수: ${input.start} ~ ${input.end}`);
  const tel = str(input.item, "MDHS_TELNO");
  if (tel) parts.push(`분양·청약 문의: ${tel}`);
  parts.push(`「${input.title}」 — 자격·순위·서류는 청약홈 공고문에서 확인하세요.`);
  return parts.join("\n");
}

/** 청약홈 상세 JSON 한 건 → NoticeDraft */
export function mapApplyhomeDetail(item: Json, kind: ApplyhomeKind, ctx: ApplyhomeMapContext): NoticeDraft | null {
  const manageNo = str(item, "HOUSE_MANAGE_NO");
  const title = str(item, "HOUSE_NM");
  if (!manageNo || !title) return null;
  const pblancNo = str(item, "PBLANC_NO") ?? "";

  const address = str(item, "HSSPLY_ADRES");
  const addrRegion = resolveRegionFromAddress(address);
  const areaName = str(item, "SUBSCRPT_AREA_CODE_NM");
  const sidos = resolveSidos(areaName, address, title);
  const sido = (sidos.length === 1 ? sidos[0] : null) ?? addrRegion?.sido ?? null;
  const region: Region | null = sido ? { sido, sigungu: addrRegion?.sido === sido ? addrRegion.sigungu : null } : null;

  const typeText = `${str(item, "HOUSE_SECD_NM") ?? ""} ${str(item, "HOUSE_DTL_SECD_NM") ?? ""}`;
  let housingType: HousingType = parseHousingType(typeText);
  if (housingType === "other" && (kind === "apt" || kind === "remndr" || kind === "pblPvtRent" || kind === "opt")) housingType = "apartment";

  const { start, end } = pickApplicationPeriod(item);
  const url = str(item, "PBLANC_URL", "HMPG_ADRES");
  const households = num(item, "TOT_SUPLY_HSHLDCO");
  const supplyType = resolveSupplyType(kind, item, title);
  const regionLabel = str(item, "SUBSCRPT_AREA_CODE_NM") ?? address ?? null;

  const complex: Complex = { name: title, address, region, housingType, households, units: [] };

  return {
    title,
    organization: str(item, "BSNS_MBY_NM", "CNSTRCT_ENTRPS_NM") ?? "사업주체 미상",
    supplyType,
    housingTypes: housingType === "other" ? [] : [housingType],
    regions: region ? [region] : sidos.map((s) => ({ sido: s, sigungu: null })),
    applicationStart: start,
    applicationEnd: end,
    announcementDate: parseIsoDate(str(item, "RCRIT_PBLANC_DE")),
    winnerAnnouncementDate: parseIsoDate(str(item, "PRZWNER_PRESNATN_DE")),
    totalHouseholds: households,
    eligibilityText: buildApplyhomeEligibilityExcerpt({
      item,
      kind,
      title,
      supplyLabel: SUPPLY_TYPE_LABELS[supplyType],
      regionLabel,
      start,
      end,
    }),
    url,
    complexes: [complex],
    sources: [
      {
        source: "applyhome",
        externalId: `${kind}:${manageNo}:${pblancNo}`,
        url,
        raw: item,
        fetchedAt: ctx.fetchedAt,
      },
    ],
  };
}

/** 주택형별 분양정보 → 세대유형. 금액(LTTOT_TOP_AMOUNT 등)은 만원 단위 */
export function mapApplyhomeModels(models: Json[]): UnitType[] {
  return models.map((m) => {
    const houseTy = str(m, "HOUSE_TY", "MODEL_NM");
    const general = num(m, "SUPLY_HSHLDCO");
    const special = num(m, "SPSPLY_HSHLDCO");
    const households = general === null && special === null ? null : (general ?? 0) + (special ?? 0);
    // 주택형 "084.9587A" 의 숫자부가 전용면적. 별도 전용면적 컬럼이 있으면 우선.
    const area = num(m, "EXCLUSE_AR") ?? toNumber(houseTy);
    return {
      name: houseTy,
      exclusiveAreaM2: area,
      households,
      deposit: manwonToWon(num(m, "LTTOT_TOP_AMOUNT", "SUPLY_AMOUNT")),
      monthlyRent: null,
    };
  });
}
