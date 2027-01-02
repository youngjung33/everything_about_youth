/** 시도 표준명 (단축형) */
export const SIDO_LIST = [
  "서울",
  "부산",
  "대구",
  "인천",
  "광주",
  "대전",
  "울산",
  "세종",
  "경기",
  "강원",
  "충북",
  "충남",
  "전북",
  "전남",
  "경북",
  "경남",
  "제주",
] as const;
/** 시·도 이름 리터럴. */
export type Sido = (typeof SIDO_LIST)[number];

/** 시·도·시·군·구 한 쌍. */
export interface Region {
  sido: Sido; // 시·도
  /** 시군구 (예: "강남구", "수원시") */
  sigungu: string | null; // 시군구 (예: "강남구", "수원시")
}

const SIDO_ALIASES: Array<[Sido, string[]]> = [
  ["서울", ["서울특별시", "서울시", "서울"]],
  ["부산", ["부산광역시", "부산시", "부산"]],
  ["대구", ["대구광역시", "대구시", "대구"]],
  ["인천", ["인천광역시", "인천시", "인천"]],
  ["광주", ["광주광역시", "광주시", "광주"]],
  ["대전", ["대전광역시", "대전시", "대전"]],
  ["울산", ["울산광역시", "울산시", "울산"]],
  ["세종", ["세종특별자치시", "세종시", "세종"]],
  ["경기", ["경기도", "경기"]],
  ["강원", ["강원특별자치도", "강원도", "강원"]],
  ["충북", ["충청북도", "충북"]],
  ["충남", ["충청남도", "충남"]],
  ["전북", ["전북특별자치도", "전라북도", "전북"]],
  ["전남", ["전라남도", "전남"]],
  ["경북", ["경상북도", "경북"]],
  ["경남", ["경상남도", "경남"]],
  ["제주", ["제주특별자치도", "제주도", "제주"]],
];

/** 법정동 시도 코드(앞 2자리) → 시도 */
const SIDO_BY_CODE: Record<string, Sido> = {
  "11": "서울",
  "26": "부산",
  "27": "대구",
  "28": "인천",
  "29": "광주",
  "30": "대전",
  "31": "울산",
  "36": "세종",
  "41": "경기",
  "42": "강원",
  "51": "강원",
  "43": "충북",
  "44": "충남",
  "45": "전북",
  "52": "전북",
  "46": "전남",
  "47": "경북",
  "48": "경남",
  "50": "제주",
};

/** 공공데이터 지역 코드 → 시·도명. */
export function sidoFromCode(code: string | null | undefined): Sido | null {
  if (!code) return null;
  return SIDO_BY_CODE[code.trim().slice(0, 2)] ?? null;
}

/** "서울특별시", "경기도 수원시", "충청남도" 등에서 시도를 추출한다. */
export function parseSido(text: string | null | undefined): Sido | null {
  return parseSidos(text)[0] ?? null;
}

/** LH `전남광주통합특별시`처럼 여러 시·도에 걸친 지역명을 표준 시·도 목록으로 바꾼다. */
export function parseSidos(text: string | null | undefined): Sido[] {
  const t = (text ?? "").trim();
  if (!t) return [];
  if (/전남\s*광주\s*통합\s*특별시/.test(t)) return ["광주", "전남"];
  const head = t.split(/\s+/)[0] ?? "";
  for (const [sido, aliases] of SIDO_ALIASES) {
    if (aliases.includes(head)) return [sido];
  }
  // 주소 중간에 포함된 경우(앞 단어가 아닐 때)를 위한 보조 매칭: 긴 이름 우선
  for (const [sido, aliases] of SIDO_ALIASES) {
    for (const alias of [...aliases].sort((a, b) => b.length - a.length)) {
      if (alias.length >= 3 && t.includes(alias)) return [sido];
    }
  }
  return [];
}

/** 주소 전체 문자열에서 시도/시군구를 추출한다. */
export function parseRegionFromAddress(address: string | null | undefined): Region | null {
  const t = (address ?? "").trim();
  if (!t) return null;
  const sido = parseSido(t);
  if (!sido) return null;
  const tokens = t.split(/\s+/);
  const idx = tokens.findIndex((tok) => SIDO_ALIASES.some(([, aliases]) => aliases.includes(tok)));
  const next = idx >= 0 ? tokens[idx + 1] : undefined;
  const sigungu = next && /[시군구]$/.test(next) ? next : null;
  return { sido, sigungu };
}

const MERGED_GJ_JN = /(?:전남\s*[·ㆍ・,/&]?\s*광주|광주\s*[·ㆍ・,/&]?\s*전남)(?:\s*통합\s*(?:특별시|특별|시)?)?(?:\s*지역\s*본부)?/g;

/** 여러 시·도를 묶어 부르는 이름 (LH 지역본부 등) */
const SIDO_GROUPS: Array<[RegExp, Sido[]]> = [
  [/대구\s*[·ㆍ・,/&]?\s*경북/, ["대구", "경북"]],
  [/대전\s*[·ㆍ・,/&]?\s*충남/, ["대전", "충남"]],
  [/부산\s*[·ㆍ・,/&]?\s*울산/, ["부산", "울산"]],
];

const GWANGJU_GU = ["광산구", "동구", "서구", "남구", "북구"];
const JEONNAM_CITIES = ["목포", "여수", "순천", "나주", "광양"];
const JEONNAM_COUNTIES = ["담양", "곡성", "구례", "고흥", "보성", "화순", "장흥", "강진", "해남", "영암", "무안", "함평", "영광", "장성", "완도", "진도", "신안"];
/** '광주' 뒤에 붙어 광주 단지를 가리키는 동네 이름 */
const GWANGJU_AREAS = [
  "첨단", "하남", "선운", "오치", "우산", "쌍촌", "효천", "수완", "두암", "각화", "도산", "용산", "동림", "운남", "월산", "진월",
  "봉선", "상무", "금호", "풍암", "신창", "신가", "일곡", "매곡", "용봉", "문흥", "운암", "임동", "학동", "계림", "산수",
  "지산", "주월", "백운", "화정", "농성", "치평", "마륵", "송정", "월곡", "비아", "신용",
  "삼각", "본촌", "월출", "장덕", "흑석", "소촌", "송암", "행암", "노대", "월남", "내방", "광천", "유촌", "동천", "방림",
];
/** '광주' 없이도 광주 단지로 보는 이름 */
const GWANGJU_STANDALONE = ["효천", "수완", "선운", "쌍촌", "두암", "각화"];
/** 광주전남혁신도시·빛가람은 나주시, 남악은 무안군에 있다. */
const JEONNAM_STANDALONE = ["빛가람", "남악"];

const START = "(?:^|[^가-힣])";
const GWANGJU_GU_RE = new RegExp(`(?:${START}|광주(?:광역시|시)?\\s*)(${GWANGJU_GU.join("|")})(?!역|매|조|분|입|비|축|성|간)`);
const GWANGJU_AREA_RE = new RegExp(`${START}광주\\s*(?:${GWANGJU_AREAS.join("|")})`);
const GWANGJU_STANDALONE_RE = new RegExp(`${START}(?:${GWANGJU_STANDALONE.join("|")})`);
const JEONNAM_NAMES = [...JEONNAM_CITIES, ...JEONNAM_COUNTIES].join("|");
const JEONNAM_RE = new RegExp(`(?:${START}|전남|전라남도)\\s*(${JEONNAM_NAMES})(?!로|대로|길)`);
const JEONNAM_STANDALONE_RE = new RegExp(`${START}(?:${JEONNAM_STANDALONE.join("|")})`);

/** 전남광주통합특별시·광주전남처럼 광주와 전남을 묶은 이름이면 true. */
export function isMergedGwangjuJeonnam(text: string | null | undefined): boolean {
  return new RegExp(MERGED_GJ_JN.source).test(text ?? "");
}

/** 시·군·구 이름 하나가 광주·전남 중 어디인지 찾는다. */
function gwangjuJeonnamSigungu(token: string): Region | null {
  if (GWANGJU_GU.includes(token)) return { sido: "광주", sigungu: token };
  const name = token.slice(0, -1);
  if (token.endsWith("시") && JEONNAM_CITIES.includes(name)) return { sido: "전남", sigungu: token };
  if (token.endsWith("군") && JEONNAM_COUNTIES.includes(name)) return { sido: "전남", sigungu: token };
  return null;
}

/** 광주·전남 묶음 안에서 문구가 가리키는 시·도만 찾는다. 단서가 없으면 빈 목록. */
export function detectGwangjuJeonnam(text: string | null | undefined): Sido[] {
  const raw = (text ?? "").trim();
  if (!raw) return [];
  const innovation = /(?:광주\s*[·ㆍ・]?\s*전남|전남\s*[·ㆍ・]?\s*광주)\s*(?:공동)?\s*혁신/.test(raw);
  const t = raw.replace(MERGED_GJ_JN, " ");
  const gwangju =
    GWANGJU_GU_RE.test(t) ||
    GWANGJU_AREA_RE.test(t) ||
    GWANGJU_STANDALONE_RE.test(t) ||
    /광주광역시/.test(t) ||
    /(?:^|[^가-힣])광주(?:\s*지역|$|[\s,·ㆍ)\]])/.test(t.replace(/광주\s*연구개발특구/g, " "));
  const jeonnam =
    innovation ||
    JEONNAM_RE.test(t) ||
    JEONNAM_STANDALONE_RE.test(t) ||
    /(?:^|[^가-힣])(?:전남|전라남도)/.test(t);
  const out: Sido[] = [];
  if (gwangju) out.push("광주");
  if (jeonnam) out.push("전남");
  return out;
}

/**
 * 출처 지역명과 제목·주소 같은 단서로 시·도 목록을 정한다. 단서는 앞선 것이 우선한다.
 *  - 전남광주 묶음: 단서로 광주 또는 전남으로 좁히고, 둘 다이거나 단서가 없으면 둘 다.
 *  - 대구경북 등 묶음: 지역명이 묶음이거나, 지역명이 비었거나('전국') '외'가 붙고 제목에 묶음이 있으면 둘 다.
 *  - 그 밖에는 parseSidos 와 같다.
 */
export function resolveSidos(regionText: string | null | undefined, ...hints: Array<string | null | undefined>): Sido[] {
  const region = (regionText ?? "").trim();
  const texts = hints.map((hint) => (hint ?? "").trim()).filter(Boolean);
  const base = parseSidos(region);
  const unknown = base.length === 0;

  if (isMergedGwangjuJeonnam(region) || (unknown && texts.some(isMergedGwangjuJeonnam))) {
    for (const text of [region, ...texts]) {
      const found = detectGwangjuJeonnam(text);
      if (found.length > 0) return found;
    }
    return ["광주", "전남"];
  }
  for (const [pattern, group] of SIDO_GROUPS) {
    if (pattern.test(region)) return [...group];
    const hinted = texts.some((text) => pattern.test(text));
    if (!hinted) continue;
    if (unknown) return [...group];
    if (/\s외$/.test(region) && group.includes(base[0]!)) return [...group];
  }
  return base;
}

/** 주소에서 시·도/시·군·구를 읽는다. 전남광주통합특별시 주소는 시·군·구로 좁히고, 좁히지 못하면 null. */
export function resolveRegionFromAddress(address: string | null | undefined): Region | null {
  const t = (address ?? "").trim();
  if (!isMergedGwangjuJeonnam(t)) return parseRegionFromAddress(t);
  const rest = t.replace(MERGED_GJ_JN, "\u0000").split("\u0000")[1] ?? "";
  const token = rest.trim().split(/[\s,()]+/)[0] ?? "";
  const exact = gwangjuJeonnamSigungu(token);
  if (exact) return exact;
  const found = detectGwangjuJeonnam(rest);
  return found.length === 1 ? { sido: found[0]!, sigungu: null } : null;
}

/** 지역 dedupe·정렬용 키. */
export function regionKey(region: Region): string {
  return `${region.sido}/${region.sigungu ?? ""}`;
}

/** 중복 제거된 지역 목록. */
export function uniqueRegions(regions: Region[]): Region[] {
  const map = new Map<string, Region>();
  for (const r of regions) {
    const key = regionKey(r);
    if (!map.has(key)) map.set(key, r);
  }
  // 시군구가 있는 항목이 있으면 같은 시도의 시군구 없는 항목은 제거하지 않는다(시도 단위 검색용으로 유지).
  return [...map.values()];
}

