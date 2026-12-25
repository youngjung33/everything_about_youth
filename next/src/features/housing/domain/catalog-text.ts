import { orderDateRange, parseIsoDate, type IsoDate } from "@/common/domain/date";
import { SUPPLY_TYPE_LABELS, SUPPLY_TYPES } from "@/features/housing/domain/enums";

const BOARD_FOOTER =
  /\s*(?:\d{4}\.\d{1,2}\.\d{1,2}\.\s*경기주택도시공사|경기주택도시공사\s*매입임대공급시설부|목록으로\s*개인정보처리방침|개인정보처리방침)/u;
const ELIGIBILITY_AFTER_FOOTER = /(?:신청\s*자격|입주자?\s*자격|입주\s*대상|신청\s*대상)/;

/** GH 상세 하단에 붙는 기관 푸터·사이트 메뉴를 걷는다. 푸터 뒤에 첨부 본문이 있으면 자격 문구부터 남긴다. */
export function stripBoardChrome(text: string): string {
  const body = text.replace(/\s+/g, " ").trim();
  const footer = BOARD_FOOTER.exec(body);
  if (!footer || footer.index === undefined) return body;
  const before = body.slice(0, footer.index).trim();
  const after = body.slice(footer.index);
  const resume = ELIGIBILITY_AFTER_FOOTER.exec(after);
  if (!resume || resume.index === undefined) return before;
  return `${before} ${after.slice(resume.index)}`.replace(/\s+/g, " ").trim();
}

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

/** 발췌 본문의 늦은 공고일·영문 공급유형 코드·게시판 하단을 표시용으로 고친다. */
export function normalizeEligibilityText(
  text: string | null,
  applicationStart: IsoDate | null,
  applicationEnd: IsoDate | null,
  title: string,
): string | null {
  const korean = koreanizeSupplyTypeCodes(text);
  if (!korean) return korean;
  const cleaned = stripBoardChrome(korean);
  if (!cleaned) return null;
  const end = orderDateRange(applicationStart, applicationEnd).end;
  if (!end) return cleaned;
  const replacement = normalizeAnnouncementDate(null, applicationStart, applicationEnd, title);
  return cleaned
    .replace(/공고일\s*[:：]\s*(\d{4}-\d{2}-\d{2})/g, (full, raw: string) => {
      if (raw <= end) return full;
      return replacement ? `공고일: ${replacement}` : "";
    })
    .replace(/\s{2,}/g, " ")
    .trim();
}
