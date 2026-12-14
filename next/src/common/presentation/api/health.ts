import { getCommonContainer, type CommonContainer } from "@/common/common-container";
import type { ApiResult } from "./respond";

/** GET /health 응답. */
export interface HealthDto {
  /** 프로세스는 살아 있다 */
  status: "ok"; // 프로세스는 살아 있다
  /** DB 등 준비가 끝났으면 true. false 이면 로드밸런서가 트래픽을 빼야 한다 */
  ready: boolean; // DB 등 준비가 끝났으면 true. false 이면 로드밸런서가 트래픽을 빼야 한다
  appEnv: string; // 실행 환경 이름
  checks: { // 상태 점검 결과
    database: "ok" | "fail"; // 데이터베이스
  };
}

/** GET /api/v1/health — 인증 없이 부를 수 있다. */
export function handleHealth(
  common: Pick<CommonContainer, "pingDatabase" | "runtimeEnv"> = getCommonContainer(),
): ApiResult<HealthDto> {
  const database = common.pingDatabase() ? "ok" : "fail";
  const ready = database === "ok";
  return {
    status: ready ? 200 : 503,
    body: {
      status: "ok",
      ready,
      appEnv: common.runtimeEnv.appEnv,
      checks: { database },
    },
  };
}
