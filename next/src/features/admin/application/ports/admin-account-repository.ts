import type { AdminAccountListSort } from "../../domain/admin-account-list-sort";
import type { AdminAccount } from "../../domain/admin-account";
import type { AdminPermissionsOverride } from "../../domain/permissions";
import type { AdminRole } from "../../domain/role";

/** 관리자 계정 저장소. 구현은 infrastructure 에만 있다. */
export interface AdminAccountRepository {
  count(): number; // 계정 수
  findByLoginId(loginId: string): Promise<AdminAccount | null>; // 로그인 id 로 조회
  findPasswordHash(loginId: string): Promise<string | null>; // 비밀번호 해시
  list(sort?: AdminAccountListSort): Promise<AdminAccount[]>; // 정렬된 목록
  insert(account: AdminAccount, passwordHash: string): Promise<void>; // 계정 추가
  updateRole(loginId: string, role: AdminRole, updatedAt: string): Promise<boolean>; // 등급 변경
  setDisabled(loginId: string, disabled: boolean, updatedAt: string): Promise<boolean>; // 비활성 여부
  updatePassword(loginId: string, passwordHash: string, updatedAt: string): Promise<boolean>; // 비밀번호 변경
  updatePermissions(loginId: string, override: AdminPermissionsOverride | null, updatedAt: string): Promise<boolean>; // 권한 덮어쓰기
}
