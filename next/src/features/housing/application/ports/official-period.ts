import type { IsoDate } from "@/common/domain/date";
import type { Notice } from "@/features/housing/domain/notice";

/**
 * 공식 원문에서 접수기간을 확인한 결과.
 * - confirmed: 원문에서 읽은 값
 * - unknown: 원문을 읽었지만 기간이 없거나, 확인할 원문이 없는 공고
 * - failed: 원문을 읽지 못해 판단할 수 없음
 */
export type OfficialPeriodCheck =
  | {
      status: "confirmed"; // 원문에서 확인함
      start: IsoDate | null; // 공식 접수 시작일
      end: IsoDate | null; // 공식 접수 마감일
      winner?: IsoDate | null; // 공식 당첨자 발표일. 원문에 없으면 undefined
      closed?: boolean; // 공식 원문이 접수마감이면 true. 모르면 생략
    }
  | { status: "unknown" }
  | { status: "failed" };

/** 공고를 저장하기 전에 공식 원문의 접수기간을 확인하는 포트 */
export interface OfficialPeriodPort {
  check(notice: Notice, today: IsoDate): Promise<OfficialPeriodCheck>; // 공고 한 건의 공식 접수기간 확인
}
