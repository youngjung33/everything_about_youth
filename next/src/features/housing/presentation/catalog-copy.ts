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
