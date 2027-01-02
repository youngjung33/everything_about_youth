import type { IsoDate } from "@/common/domain/date";
import type { HousingType, NoticeStatus, SourceId, SupplyType } from "@/features/housing/domain/enums";
import type { Notice } from "@/features/housing/domain/notice";
import type { Sido } from "@/common/domain/region";

/** 공고 목록 정렬 */
export type NoticeSort = "deadline" | "latest";

/** 공고 검색 조건 */
export interface NoticeSearchQuery {
  /** 상태 계산 기준일 */
  today: IsoDate; // 상태 계산 기준일
  sidos?: Sido[]; // 시·도 필터
  sigungu?: string; // 시·군·구 필터
  supplyTypes?: SupplyType[]; // 공급 유형 필터
  housingTypes?: HousingType[]; // 주택 유형 필터
  /** 비어 있으면 접수중+접수예정 */
  statuses?: NoticeStatus[]; // 비어 있으면 접수중+접수예정
  /** 최소 보증금(분양가)이 이 값 이하인 공고. 금액 미상 공고는 포함 */
  maxDeposit?: number; // 최소 보증금(분양가)이 이 값 이하인 공고. 금액 미상 공고는 포함
  maxMonthlyRent?: number; // 최대 월세 상한
  /** 전용면적 범위(㎡)와 겹치는 공고 */
  minAreaM2?: number; // 전용면적 범위(㎡)와 겹치는 공고
  maxAreaM2?: number; // 최대 전용면적(㎡)
  keyword?: string; // 검색어
  sort: NoticeSort; // 정렬 기준
  /** 생략하면 전체 반환 */
  limit?: number; // 생략하면 전체 반환
  offset?: number; // 건너뛸 건수
}

/** 공고 검색 결과 */
export interface NoticeSearchResult {
  items: Notice[]; // 결과 목록
  /** limit/offset 적용 전 전체 건수 */
  total: number; // limit/offset 적용 전 전체 건수
}

/** 대량 upsert 집계 */
export interface UpsertResult {
  inserted: number; // 신규 삽입 건수
  updated: number; // 기존 갱신 건수
}

/** 공고 저장소 포트. 1차는 SQLite, 2차는 Supabase(Postgres)로 구현체만 교체한다. */
export interface NoticeRepository {
  search(query: NoticeSearchQuery): Promise<NoticeSearchResult>; // 조건으로 검색
  findById(id: string): Promise<Notice | null>; // id로 단건 조회
  /** 여러 id 를 한 번에 조회한다. 없는 id 는 빠진다. */
  findByIds(ids: string[]): Promise<Notice[]>; // 여러 id 를 한 번에 조회한다
  /** incoming 과 병합키·소스 외부ID·같은 블록 마감이 같은 기존 공고들을 반환한다. */
  findExistingFor(incoming: Notice[]): Promise<Notice[]>; // incoming 과 병합키·소스 외부ID·같은 블록 마감이 같은 기존 공고들을 반환한다
  upsertMany(notices: Notice[]): Promise<UpsertResult>; // 대량 upsert
  /** 병합으로 흡수된 중복 공고를 지운다. */
  deleteByIds?(ids: string[]): Promise<void>; // 병합으로 흡수된 중복 공고를 지운다
  /** 이번 수집에 없는 게시판 공고 중 마감일이 비어 있는 건을 종료로 닫는다. */
  closeUndatedMissing?(source: SourceId, keepExternalIds: readonly string[], today: IsoDate): Promise<number>; // 이번 수집에 없는 게시판 공고 중 마감일이 비어 있는 건을 종료로 닫는다
  /** 출처가 이 소스뿐이고 마감일이 비어 있으며 목록에서 사라진 공고를 닫는다. */
  closeUndatedExclusive?(source: SourceId, keepExternalIds: readonly string[], today: IsoDate): Promise<number>; // 단일 출처 무날짜 공고 종료
  /** 저장된 원본·제목으로 모든 공고의 공급유형·지역을 현재 규칙에 맞춘다. */
  repairClassification?(): Promise<number>; // 저장된 분류·지역 보정
  /** 저장된 LH 원본 지역명으로 비어 있는 공고 지역을 채운다. */
  backfillLhRegions?(): Promise<number>; // 저장된 LH 원본 지역명으로 비어 있는 공고 지역을 채운다
  /** 같은 제목의 새 공고가 수집됐는데 이전 외부 ID 가 빠진 건을 어제 마감으로 닫는다. */
  closeSupersededMissing?(source: SourceId, keepExternalIds: readonly string[], today: IsoDate): Promise<number>; // 같은 제목의 새 공고가 수집됐는데 이전 외부 ID 가 빠진 건을 어제 마감으로 닫는다
  /** 아직 접수·예정이거나 최근에 닫힌 LH 공고, 그리고 마이홈 LH 원문 공고의 상세 주소를 반환한다. */
  listLhStatusTargets?(today: IsoDate): Promise<Array<{ id: string; urls: string[] }>>; // 아직 접수·예정이거나 최근에 닫힌 LH 공고, 마이홈 LH 원문 공고의 상세 주소
  /** 마이홈만 있고 공식 원문 주소가 있는 열린 공고를 반환한다. */
  listOfficialPeriodTargets?(today: IsoDate): Promise<Array<{ id: string; title: string; urls: string[] }>>; // 마이홈만 있고 공식 원문 주소가 있는 열린 공고
  /** 공식 원문에서 읽은 접수 기간으로 날짜를 고친다. */
  applyOfficialPeriod?(id: string, start: IsoDate | null, end: IsoDate | null): Promise<void>; // 공식 원문에서 읽은 접수 기간으로 날짜를 고친다
  /** 공식 원문에서 읽은 당첨자 발표일로 고친다. */
  applyOfficialWinnerDate?(id: string, date: IsoDate | null): Promise<void>; // 공식 원문에서 읽은 당첨자 발표일로 고친다
  /** 지정한 공고를 공식 마감으로 표시한다. 접수 마감일은 그대로 둔다. */
  closeNoticeIds?(ids: readonly string[], today: IsoDate): Promise<number>; // 지정한 공고를 공식 마감으로 표시한다
  /** 공식 원문이 다시 열린 공고의 공식 마감 표시를 해제한다. */
  reopenNoticeIds?(ids: readonly string[]): Promise<number>; // 공식 원문이 다시 열린 공고의 공식 마감 표시를 해제한다
}
