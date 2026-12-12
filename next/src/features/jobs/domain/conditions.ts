/** 지원 경력 조건 */
export const CAREER_LEVELS = ["newcomer", "experienced", "any"] as const;
/** 경력 조건 코드. */
export type CareerLevel = (typeof CAREER_LEVELS)[number];

/** 경력 조건 한글 라벨. */
export const CAREER_LABELS: Record<CareerLevel, string> = {
  newcomer: "신입",
  experienced: "경력",
  any: "경력 무관",
};

/** 최소 학력 조건 */
export const EDUCATION_LEVELS = ["any", "high_school", "college", "university", "graduate"] as const;
/** 학력 조건 코드. */
export type EducationLevel = (typeof EDUCATION_LEVELS)[number];

/** 학력 조건 한글 라벨. */
export const EDUCATION_LABELS: Record<EducationLevel, string> = {
  any: "학력 무관",
  high_school: "고졸 이상",
  college: "초대졸 이상",
  university: "대졸 이상",
  graduate: "석사 이상",
};

const compact = (text: string | null | undefined) => (text ?? "").replace(/\s+/g, "");

/** 고용24 경력 문구(신입, 경력(2년 이상), 관계없음 …)를 코드로 바꾼다. 알 수 없으면 null. */
export function parseCareerLevel(text: string | null | undefined): CareerLevel | null {
  const t = compact(text);
  if (!t) return null;
  if (t.includes("관계없") || t.includes("무관")) return "any";
  const newcomer = t.includes("신입");
  const experienced = t.includes("경력");
  if (newcomer && experienced) return "any";
  if (newcomer) return "newcomer";
  if (experienced) return "experienced";
  return null;
}

/** 고용24 최소 학력 문구(학력무관, 고졸, 대졸(2~3년) …)를 코드로 바꾼다. 알 수 없으면 null. */
export function parseEducationLevel(text: string | null | undefined): EducationLevel | null {
  const t = compact(text);
  if (!t) return null;
  if (t.includes("무관") || t.includes("관계없")) return "any";
  if (t.includes("박사") || t.includes("석사") || t.includes("대학원")) return "graduate";
  if (t.includes("2~3년") || t.includes("2-3년") || t.includes("초대졸") || t.includes("전문대")) return "college";
  if (t.includes("대졸") || t.includes("대학")) return "university";
  if (t.includes("고졸") || t.includes("고등") || t.includes("중졸") || t.includes("초졸")) return "high_school";
  return null;
}

/** 신입이 지원할 수 있는 경력 조건인지 */
export function acceptsNewcomer(level: CareerLevel | null | undefined): boolean {
  return level === "newcomer" || level === "any";
}

/** 급여 형태(연봉·월급 …)와 금액 문구를 한 줄로 합친다. 금액이 없으면 null. */
export function formatPayLabel(kind: string | null | undefined, amount: string | null | undefined): string | null {
  const pay = amount?.trim();
  if (!pay) return null;
  const k = kind?.trim();
  return k && !pay.startsWith(k) ? `${k} ${pay}` : pay;
}
