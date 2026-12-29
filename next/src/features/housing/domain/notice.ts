import { orderDateRange, type IsoDate } from "@/common/domain/date";
import type { HousingType, NoticeStatus, SourceId, SupplyType } from "./enums";
import type { Region } from "@/common/domain/region";

/** 세대(평형) 유형. 금액은 원 단위. */
export interface UnitType {
  name: string | null; // 세대 유형 이름
  /** 전용면적(㎡) */
  exclusiveAreaM2: number | null; // 전용면적(㎡)
  households: number | null; // 세대 수
  /** 임대보증금 또는 분양가(원) */
  deposit: number | null; // 보증금 또는 분양가(원)
  /** 월 임대료(원) */
  monthlyRent: number | null; // 월 임대료(원)
}

/** 단지 */
export interface Complex {
  name: string | null; // 단지 이름
  address: string | null; // 단지 주소
  region: Region | null; // 단지 지역
  housingType: HousingType; // 주택 유형
  households: number | null; // 세대 수
  units: UnitType[]; // 세대 유형 목록
}

/** 공고의 원본 출처 */
export interface NoticeSourceRef {
  source: SourceId; // 수집 소스
  externalId: string; // 원본 외부 id
  url: string | null; // 원본 안내 주소. 없으면 null
  /** 원본 응답(디버깅/재파싱용). 직렬화 가능한 값만 담는다. */
  raw: unknown; // 원본 응답
  fetchedAt: string; // 수집 시각
}

/** 임대주택 공고. 금액은 원, 날짜는 YYYY-MM-DD. */
export interface Notice {
  id: string; // 내부 id
  /** 소스 간 중복 병합 키 */
  mergeKey: string; // 중복 병합 키
  title: string; // 공고 제목
  organization: string; // 운영·주관 기관
  supplyType: SupplyType; // 공급 유형
  housingTypes: HousingType[]; // 주택 유형 목록
  regions: Region[]; // 지역 목록
  applicationStart: IsoDate | null; // 신청·접수 시작일
  applicationEnd: IsoDate | null; // 신청·접수 종료일
  /** 공식 원문·목록이 접수마감이면 true. 마감일이 오늘이어도 마감으로 본다. */
  receptionClosed?: boolean; // 공식 접수마감 여부
  announcementDate: IsoDate | null; // 공고일
  winnerAnnouncementDate: IsoDate | null; // 당첨자 발표일
  totalHouseholds: number | null; // 전체 공급 세대
  /** 자격/신청 안내 발췌(수집 본문, 있으면) */
  eligibilityText: string | null; // 자격·신청 안내 발췌
  /** 기관 공고 URL (검증·더 보기) */
  url: string | null; // 기관 안내 주소. 없으면 null
  complexes: Complex[]; // 단지 목록
  sources: NoticeSourceRef[]; // 출처 목록
}

/** 소스 어댑터가 만들어내는 입력 (id/mergeKey는 도메인이 부여) */
export type NoticeDraft = Omit<Notice, "id" | "mergeKey">;

/** 접수 상태. 날짜가 모두 없으면 상시모집으로 보고 접수중으로 취급한다. */
export function getNoticeStatus(
  notice: Pick<Notice, "applicationStart" | "applicationEnd" | "receptionClosed">,
  today: IsoDate,
): NoticeStatus {
  if (notice.receptionClosed) return "closed";
  const { start, end } = orderDateRange(notice.applicationStart, notice.applicationEnd);
  if (end && end < today) return "closed";
  if (start && start > today) return "upcoming";
  return "open";
}

/** 단지 세대유형에서 뽑은 가격·면적 요약. */
export interface NoticePriceAreaSummary {
  minDeposit: number | null; // 최소 보증금(원)
  minMonthlyRent: number | null; // 최소 월세(원)
  minAreaM2: number | null; // 최소 면적(㎡)
  maxAreaM2: number | null; // 최대 면적(㎡)
}

/** 공고의 세대유형에서 최소 보증금·월세와 면적 범위를 만든다. */
export function summarizeUnits(notice: Pick<Notice, "complexes">): NoticePriceAreaSummary {
  const units = notice.complexes.flatMap((c) => c.units);
  const min = (values: Array<number | null>) => {
    const nums = values.filter((v): v is number => v !== null && Number.isFinite(v));
    return nums.length ? Math.min(...nums) : null;
  };
  const max = (values: Array<number | null>) => {
    const nums = values.filter((v): v is number => v !== null && Number.isFinite(v));
    return nums.length ? Math.max(...nums) : null;
  };
  return {
    minDeposit: min(units.map((u) => u.deposit)),
    minMonthlyRent: min(units.map((u) => u.monthlyRent)),
    minAreaM2: min(units.map((u) => u.exclusiveAreaM2)),
    maxAreaM2: max(units.map((u) => u.exclusiveAreaM2)),
  };
}

