import { orderDateRange, parseIsoDate, type IsoDate } from "@/common/domain/date";
import { SUPPLY_TYPE_LABELS, SUPPLY_TYPES } from "@/features/housing/domain/enums";

/** 이미 저장된 청약홈 발췌의 영문 공급유형 코드를 한글 라벨로 바꾼다. */
export function koreanizeSupplyTypeCodes(text: string | null): string | null {
  if (!text) return text;
  let out = text;
  for (const code of SUPPLY_TYPES) {
    out = out.replaceAll(code, SUPPLY_TYPE_LABELS[code]);
  }
  return out;
}

/** 제목의 모집공고일·공고일을 ISO 날짜로 읽는다. */
export function titleAnnouncementDate(title: string): IsoDate | null {
  const m = title.match(/(?:모집)?공고일\s*[:：]?\s*(\d{4}\s*[.\-/년]\s*\d{1,2}\s*[.\-/월]\s*\d{1,2}|\d{8})/);
  return m ? parseIsoDate(m[1]) : null;
}

/** 마감보다 늦은 저장 공고일은 제목 공고일 또는 null 로 바꾼다. */
export function normalizeAnnouncementDate(
  announcementDate: IsoDate | null,
  applicationStart: IsoDate | null,
  applicationEnd: IsoDate | null,
  title: string,
): IsoDate | null {
  const end = orderDateRange(applicationStart, applicationEnd).end;
  if (announcementDate && (!end || announcementDate <= end)) return announcementDate;
  const fromTitle = titleAnnouncementDate(title);
  if (fromTitle && (!end || fromTitle <= end)) return fromTitle;
  return null;
}

/** 발췌 본문의 늦은 공고일과 영문 공급유형 코드를 저장용으로 고친다. */
export function normalizeEligibilityText(
  text: string | null,
  applicationStart: IsoDate | null,
  applicationEnd: IsoDate | null,
  title: string,
): string | null {
  const korean = koreanizeSupplyTypeCodes(text);
  if (!korean) return korean;
  const end = orderDateRange(applicationStart, applicationEnd).end;
  if (!end) return korean;
  const replacement = normalizeAnnouncementDate(null, applicationStart, applicationEnd, title);
  return korean
    .replace(/공고일\s*[:：]\s*(\d{4}-\d{2}-\d{2})/g, (full, raw: string) => {
      if (raw <= end) return full;
      return replacement ? `공고일: ${replacement}` : "";
    })
    .replace(/\s{2,}/g, " ")
    .trim();
}
