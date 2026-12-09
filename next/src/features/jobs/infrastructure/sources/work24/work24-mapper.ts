import { parseIsoDate } from "@/common/domain/date";
import { parseRegionFromAddress } from "@/common/domain/region";
import { isRecord, str, type Json } from "@/common/infrastructure/http/mapping";
import { formatPayLabel, parseCareerLevel, parseEducationLevel } from "@/features/jobs/domain/conditions";
import { inferHireTypeFromText } from "@/features/jobs/domain/enums";
import type { JobPostingDraft } from "@/features/jobs/domain/job-posting";

/** 고용24 wanted 한 건을 채용 초안으로 바꾼다. 제목이나 공고번호가 없으면 null. */
export function mapWork24Wanted(raw: Json, fetchedAt: string): JobPostingDraft | null {
  const externalId = str(raw, "wantedAuthNo", "wantedAuthNo1");
  const title = str(raw, "title", "wantedTitle", "empWantedTitle");
  if (!externalId || !title) return null;

  const organization = str(raw, "company", "corpNm", "coNm") ?? "기업명 없음";
  const regionText = str(raw, "region", "workRegion", "basicAddr");
  const region = parseRegionFromAddress(regionText);
  const career = str(raw, "career");
  const education = str(raw, "minEdubg", "maxEdubg");
  const payKind = str(raw, "salTpNm");
  const pay = str(raw, "sal");
  const url = str(raw, "wantedInfoUrl", "wantedMobileInfoUrl", "empWantedHomepgDetail");
  const summary = [career, education, payKind && pay ? `${payKind} ${pay}` : pay, regionText].filter(Boolean).join(" · ");

  return {
    title,
    organization,
    hireTypeId: inferHireTypeFromText(`${title} ${career ?? ""} ${organization}`),
    tags: ["고용24", ...(career ? [career] : [])],
    regions: region ? [region] : [],
    applicationStart: parseIsoDate(str(raw, "regDt")),
    applicationEnd: parseIsoDate(str(raw, "closeDt")),
    announcementDate: parseIsoDate(str(raw, "regDt")),
    summary: summary || null,
    url,
    careerLevel: parseCareerLevel(career),
    educationLevel: parseEducationLevel(str(raw, "minEdubg")),
    payLabel: formatPayLabel(payKind, pay),
    sources: [{ source: "work24", externalId, url, raw, fetchedAt }],
  };
}

/** 상세 조회의 직무 내용을 목록 요약 뒤에 붙인다. 본문이 없으면 목록 요약을 유지한다. */
export function mergeWork24Detail(draft: JobPostingDraft, detail: Json): JobPostingDraft {
  const body = work24FieldText(detail, "jobCont", "jobConts", "dtlRecrCont", "empWantedCont");
  if (!body) return draft;
  const head = draft.summary?.trim() ?? "";
  if (head === body || head.includes(body)) return draft;
  return { ...draft, summary: head ? `${head}\n${body}` : body };
}

function work24FieldText(detail: Json, ...keys: string[]): string | null {
  for (const key of keys) {
    if (!(key in detail)) continue;
    const text = plainWork24Text(detail[key]);
    if (text) return text;
  }
  return null;
}

function plainWork24Text(value: unknown): string | null {
  const raw = collectText(value);
  if (!raw) return null;
  const text = raw
    .replace(/<br\s*\/?>/gi, "\n")
    .replace(/<[^>]+>/g, " ")
    .replace(/&nbsp;|\u00a0/g, " ")
    .replace(/[ \t]+\n/g, "\n")
    .replace(/\n{3,}/g, "\n\n")
    .replace(/[ \t]{2,}/g, " ")
    .trim();
  return text || null;
}

function collectText(value: unknown): string | null {
  if (typeof value === "string") return value;
  if (typeof value === "number" || typeof value === "boolean") return String(value);
  if (Array.isArray(value)) {
    const parts = value.map(collectText).filter((part): part is string => Boolean(part));
    return parts.length > 0 ? parts.join("\n") : null;
  }
  if (isRecord(value)) {
    const parts = Object.values(value).map(collectText).filter((part): part is string => Boolean(part));
    return parts.length > 0 ? parts.join("\n") : null;
  }
  return null;
}
