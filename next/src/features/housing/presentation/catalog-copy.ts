import type { IsoDate } from "@/common/domain/date";
import {
  koreanizeSupplyTypeCodes,
  normalizeAnnouncementDate,
  normalizeEligibilityText,
  titleAnnouncementDate,
} from "@/features/housing/domain/catalog-text";

export { koreanizeSupplyTypeCodes, titleAnnouncementDate };

/** 마감보다 늦은 저장 공고일은 제목 공고일 또는 null 로 바꾼다. */
export function displayAnnouncementDate(
  announcementDate: IsoDate | null,
  applicationStart: IsoDate | null,
  applicationEnd: IsoDate | null,
  title: string,
): IsoDate | null {
  return normalizeAnnouncementDate(announcementDate, applicationStart, applicationEnd, title);
}

/** 발췌 본문의 늦은 공고일과 영문 공급유형 코드를 표시용으로 고친다. */
export function displayEligibilityText(
  text: string | null,
  applicationStart: IsoDate | null,
  applicationEnd: IsoDate | null,
  title: string,
): string | null {
  return normalizeEligibilityText(text, applicationStart, applicationEnd, title);
}
