import {
  detectGwangjuJeonnam,
  isMergedGwangjuJeonnam,
  regionKey,
  resolveRegionFromAddress,
  resolveSidos,
  uniqueRegions,
  type Region,
  type Sido,
} from "@/common/domain/region";
import { refineSupplyType } from "./enums";
import type { Complex, NoticeDraft, NoticeSourceRef } from "./notice";

type Raw = Record<string, unknown>;

function rawRows(source: NoticeSourceRef): Raw[] {
  const rows = Array.isArray(source.raw) ? source.raw : [source.raw];
  return rows.filter((row): row is Raw => typeof row === "object" && row !== null);
}

function text(row: Raw, ...keys: string[]): string {
  for (const key of keys) {
    const value = row[key];
    if (typeof value === "string" && value.trim()) return value.trim();
  }
  return "";
}

const REGION_KEYS = ["CNP_CD_NM", "brtcNm", "brtcCodeNm", "mhshldBrtcCodeNm", "lfstsAreaBrtcCodeNm", "SUBSCRPT_AREA_CODE_NM", "sidoText"];
const ADDRESS_KEYS = ["fullAdres", "rnAdres", "adres", "hsmpAdres", "HSSPLY_ADRES"];

const isGwangjuJeonnam = (sido: Sido) => sido === "광주" || sido === "전남";

/** 단지 하나의 주소·이름으로 광주/전남을 가린다. */
function complexRegion(complex: Complex): Region | null {
  const fromAddress = resolveRegionFromAddress(complex.address);
  if (fromAddress && isGwangjuJeonnam(fromAddress.sido)) return fromAddress;
  const sigungu = complex.region?.sigungu ?? null;
  for (const hint of [sigungu, complex.address, complex.name]) {
    const found = detectGwangjuJeonnam(hint);
    if (found.length === 1) return { sido: found[0]!, sigungu };
    if (found.length > 1) return null;
  }
  return null;
}

/** 전남광주 묶음 공고의 지역과 단지 지역을 다시 정한다. */
function repairGwangjuJeonnam<T extends NoticeDraft>(notice: T, rows: Raw[]): T {
  const others = notice.regions.filter((region) => !isGwangjuJeonnam(region.sido));
  const fixed = notice.complexes.map((complex) =>
    complex.region && !isGwangjuJeonnam(complex.region.sido) ? complex.region : complexRegion(complex),
  );
  const rowHints = rows
    .map((row) => {
      const found = resolveRegionFromAddress(text(row, ...ADDRESS_KEYS));
      if (found && isGwangjuJeonnam(found.sido)) return found.sido;
      const detected = detectGwangjuJeonnam(text(row, "signguNm") || text(row, "hsmpNm"));
      return detected.length === 1 ? detected[0]! : null;
    })
    .filter((sido): sido is Sido => sido !== null);

  const fromComplexes = new Set<Sido>([
    ...fixed.flatMap((region) => (region && isGwangjuJeonnam(region.sido) ? [region.sido] : [])),
    ...rowHints,
  ]);
  const fromTitle = detectGwangjuJeonnam(notice.title);
  // 단지 단서가 있으면 우선하고, 제목이 양쪽을 가리키면 제목 쪽도 보탠다.
  const chosen = new Set<Sido>(fromComplexes.size > 0 ? fromComplexes : fromTitle);
  if (fromComplexes.size > 0 && fromTitle.length > 1) for (const sido of fromTitle) chosen.add(sido);
  if (chosen.size === 0) {
    chosen.add("광주");
    chosen.add("전남");
  }
  const only = chosen.size === 1 ? [...chosen][0]! : null;

  const complexes = notice.complexes.map((complex, i) => {
    const region = fixed[i] ?? (only ? { sido: only, sigungu: complex.region?.sigungu ?? null } : null);
    return { ...complex, region };
  });
  const regions: Region[] = [];
  for (const sido of ["광주", "전남"] as const) {
    if (!chosen.has(sido)) continue;
    const specific = complexes.flatMap((c) => (c.region?.sido === sido && c.region.sigungu ? [c.region] : []));
    regions.push(...(specific.length > 0 ? specific : [{ sido, sigungu: null }]));
  }
  return { ...notice, regions: uniqueRegions([...others, ...regions]), complexes };
}

/** 청약홈 묶음 이름 때문에 민간임대로 저장된 오피스텔·도시형 분양을 되돌린다. */
function repairUrbty(notice: NoticeDraft): NoticeDraft["supplyType"] {
  if (notice.supplyType !== "private_rental" || notice.sources.length === 0) return notice.supplyType;
  const sale = notice.sources.every((source) => {
    if (source.source !== "applyhome" || !source.externalId.startsWith("urbty:")) return false;
    const rows = rawRows(source);
    return rows.length > 0 && rows.every((row) => {
      const detail = text(row, "HOUSE_DTL_SECD_NM");
      return detail !== "" && !/임대/.test(detail + text(row, "RENT_SECD_NM"));
    });
  });
  return sale ? "private_sale" : notice.supplyType;
}

/** 저장된 원본과 제목으로 공급유형·지역을 현재 규칙에 맞춘다. 여러 번 적용해도 결과가 같다. */
export function normalizeCatalogClassification<T extends NoticeDraft>(notice: T): T {
  if (notice.sources.length > 0 && notice.sources.every((source) => source.source === "demo")) return notice;
  const supplyType = refineSupplyType(repairUrbty(notice), notice.title);
  let refined = supplyType === notice.supplyType ? notice : { ...notice, supplyType };
  const stale = "공급유형: 민간임대";
  if (supplyType === "private_sale" && notice.eligibilityText?.includes(stale) && notice.sources.some((s) => s.source === "applyhome")) {
    refined = { ...refined, eligibilityText: notice.eligibilityText.replace(stale, "공급유형: 민간분양") };
  }

  const rows = notice.sources
    .filter((source) => source.source === "lh" || source.source === "myhome")
    .flatMap(rawRows);
  if (rows.length === 0) return refined;
  const regionTexts = rows.map((row) => text(row, ...REGION_KEYS));

  const onlyGwangjuJeonnam = refined.regions.every((region) => isGwangjuJeonnam(region.sido));
  const merged =
    regionTexts.some(isMergedGwangjuJeonnam) ||
    rows.some((row) => isMergedGwangjuJeonnam(text(row, ...ADDRESS_KEYS))) ||
    refined.complexes.some((complex) => isMergedGwangjuJeonnam(complex.address)) ||
    (onlyGwangjuJeonnam && isMergedGwangjuJeonnam(refined.title) && regionTexts.every((t) => resolveSidos(t).length === 0));
  if (merged) return repairGwangjuJeonnam(refined, rows);

  const present = new Set(refined.regions.map((region) => region.sido));
  const added: Region[] = [];
  for (const regionText of new Set(regionTexts)) {
    const sidos = resolveSidos(regionText, refined.title);
    if (sidos.length < 2) continue;
    for (const sido of sidos) {
      if (present.has(sido)) continue;
      present.add(sido);
      added.push({ sido, sigungu: null });
    }
  }
  return added.length > 0 ? { ...refined, regions: [...refined.regions, ...added] } : refined;
}

/** 공급유형·지역이 달라졌으면 true. */
export function classificationChanged(before: NoticeDraft, after: NoticeDraft): boolean {
  const key = (notice: NoticeDraft) =>
    JSON.stringify([
      notice.supplyType,
      notice.eligibilityText,
      notice.applicationStart,
      notice.applicationEnd,
      [...new Set([...notice.regions, ...notice.complexes.flatMap((c) => (c.region ? [c.region] : []))].map(regionKey))].sort(),
      notice.complexes.map((c) => (c.region ? regionKey(c.region) : "")),
    ]);
  return key(before) !== key(after);
}
