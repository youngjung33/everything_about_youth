/** 관리자 세션 저장소. 구현은 infrastructure 에만 있다. */
export interface AdminSessionRepository {
  create(id: string, loginId: string, expiresAt: string, createdAt: string): Promise<void>; // 세션 생성
  findActive(id: string, nowIso: string): Promise<{ loginId: string } | null>; // 살아 있는 세션
  revoke(id: string): Promise<void>; // 한 세션 폐기
  revokeAllFor(loginId: string): Promise<void>; // 그 계정의 모든 세션 폐기
}
