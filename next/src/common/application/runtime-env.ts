/** 배포 환경 이름. 로그·오류 태그로 쓴다. */
export type AppEnv = "dev" | "stage" | "prod";

/** APP_ENV·배포 구분. */
export interface RuntimeEnv {
  appEnv: AppEnv; // 실행 환경 이름
}
