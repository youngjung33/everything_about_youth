import { parseIsoDate } from "@/common/domain/date";
import { parseRegionFromAddress } from "@/common/domain/region";
import { str, type Json } from "@/common/infrastructure/http/mapping";
import { inferHireTypeFromText } from "@/features/jobs/domain/enums";
import type { JobPostingDraft } from "@/features/jobs/domain/job-posting";

/** 고용24 wanted 한 건을 채용 초안으로 바꾼다. 제목이나 공고번호가 없으면 null. */
export function mapWork24Wanted(raw: Json, fetchedAt: string): JobPostingDraft | null {
  const externalId = str(raw, "wantedAuthNo", "wantedAuthNo1");
  const title = str(raw, "title", "wantedTitle");
  if (!externalId || !title) return null;

  const organization = str(raw, "company", "corpNm") ?? "기업명 없음";
  const regionText = str(raw, "region", "workRegion");
  const region = parseRegionFromAddress(regionText);
  const career = str(raw, "career");
  const education = str(raw, "minEdubg", "maxEdubg");
  const payKind = str(raw, "salTpNm");
  const pay = str(raw, "sal");
  const url = str(raw, "wantedInfoUrl", "wantedMobileInfoUrl");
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
    sources: [{ source: "work24", externalId, url, raw, fetchedAt }],
  };
}
