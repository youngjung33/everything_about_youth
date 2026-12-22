import { describe, expect, it } from "vitest";
import { extractDocumentText, extractPdfText } from "@/common/infrastructure/crawler/pdf-text";

function minimalPdf(text: string): Uint8Array {
  const hex = `FEFF${[...text].map((ch) => ch.charCodeAt(0).toString(16).padStart(4, "0").toUpperCase()).join("")}`;
  const stream = `BT /F1 12 Tf 10 700 Td <${hex}> Tj ET`;
  return new TextEncoder().encode(`%PDF-1.4\n1 0 obj\n<< /Length ${stream.length} >>\nstream\n${stream}\nendstream\nendobj\n%%EOF\n`);
}

describe("pdf text", () => {
  it("PDF 가 아니면 글자를 비운다", () => {
    expect(extractPdfText(new Uint8Array([1, 2, 3, 4, 5, 6, 7, 8]))).toBeNull();
    expect(extractDocumentText(new Uint8Array([1, 2, 3]), "notice.hwp")).toBeNull();
  });

  it("빈 바이트는 글자를 비운다", () => {
    expect(extractPdfText(new Uint8Array())).toBeNull();
  });

  it("잘린 HWP 는 글자를 비운다", () => {
    expect(extractDocumentText(new Uint8Array([0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1]), "notice.hwp")).toBeNull();
  });

  it("최소 PDF 에서 본문을 읽는다", () => {
    expect(extractPdfText(minimalPdf("접수기간테스트"))).toContain("접수기간테스트");
  });

  it("HWP 공고문에서 접수기간 글자를 읽는다", () => {
    const text = extractDocumentText(minimalHwp("접수기간 : 2026. 12. 01. ~ 2026. 12. 31."), "notice.hwp");
    expect(text).toContain("접수기간");
    expect(text).toContain("2026. 12. 31.");
  });
});

function minimalHwp(text: string): Uint8Array {
  const header = new Uint8Array(256);
  header.set(new TextEncoder().encode("HWP Document File"), 0);
  header[35] = 5;
  const utf16: number[] = [];
  for (const unit of text.split("").map((ch) => ch.charCodeAt(0))) {
    utf16.push(unit & 0xff, unit >> 8);
  }
  utf16.push(0x0d, 0x00);
  const recSize = utf16.length;
  const headerWord = 67 | (recSize << 20);
  const payload = new Uint8Array(4 + utf16.length);
  payload[0] = headerWord & 0xff;
  payload[1] = (headerWord >> 8) & 0xff;
  payload[2] = (headerWord >> 16) & 0xff;
  payload[3] = (headerWord >> 24) & 0xff;
  payload.set(utf16, 4);
  return oleFile({ FileHeader: header, "BodyText/Section0": payload });
}

function oleFile(streams: Record<string, Uint8Array>): Uint8Array {
  const sectorSize = 512;
  const minRegular = 4096;
  const padded: Record<string, Uint8Array> = {};
  for (const [key, bytes] of Object.entries(streams)) {
    const raw = bytes.length < minRegular ? minRegular : bytes.length;
    const size = Math.ceil(raw / sectorSize) * sectorSize;
    const out = new Uint8Array(size);
    out.set(bytes);
    padded[key] = out;
  }
  const fat = new Array<number>(128).fill(0xffffffff);
  fat[0] = 0xfffffffd;
  fat[1] = 0xfffffffe;
  let nextSector = 2;
  const starts: Record<string, number> = {};
  const sizes: Record<string, number> = {};
  const dataSectors: Uint8Array[] = [];
  const addStream = (key: string, bytes: Uint8Array) => {
    starts[key] = nextSector;
    sizes[key] = bytes.length;
    const count = bytes.length / sectorSize;
    for (let i = 0; i < count; i++) {
      const sector = nextSector + i;
      fat[sector] = i === count - 1 ? 0xfffffffe : sector + 1;
      dataSectors.push(bytes.subarray(i * sectorSize, (i + 1) * sectorSize));
    }
    nextSector += count;
  };
  addStream("FileHeader", padded.FileHeader!);
  addStream("BodyText/Section0", padded["BodyText/Section0"]!);
  const header = new Uint8Array(sectorSize);
  header.set([0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1], 0);
  const u16 = (offset: number, value: number) => {
    header[offset] = value & 0xff;
    header[offset + 1] = (value >> 8) & 0xff;
  };
  const u32 = (buf: Uint8Array, offset: number, value: number) => {
    buf[offset] = value & 0xff;
    buf[offset + 1] = (value >> 8) & 0xff;
    buf[offset + 2] = (value >> 16) & 0xff;
    buf[offset + 3] = (value >> 24) & 0xff;
  };
  u16(0x1a, 0x003e);
  u16(0x1c, 0xfffe);
  u16(0x1e, 9);
  u16(0x20, 6);
  u32(header, 0x2c, 1);
  u32(header, 0x30, 1);
  u32(header, 0x38, 4096);
  u32(header, 0x3c, 0xfffffffe);
  u32(header, 0x40, 0);
  u32(header, 0x44, 0xfffffffe);
  u32(header, 0x48, 0);
  u32(header, 0x4c, 0);
  for (let i = 1; i < 109; i++) u32(header, 0x4c + i * 4, 0xffffffff);
  const fatSector = new Uint8Array(sectorSize);
  for (let i = 0; i < fat.length; i++) u32(fatSector, i * 4, fat[i]!);
  const dirEntry = (name: string, type: number, child: number, left: number, right: number, start: number, size: number) => {
    const entry = new Uint8Array(128);
    for (let i = 0; i < name.length; i++) {
      entry[i * 2] = name.charCodeAt(i) & 0xff;
      entry[i * 2 + 1] = name.charCodeAt(i) >> 8;
    }
    entry[64] = (name.length + 1) * 2;
    entry[66] = type;
    entry[67] = 1;
    u32(entry, 68, left);
    u32(entry, 72, right);
    u32(entry, 76, child);
    u32(entry, 116, start);
    u32(entry, 120, size);
    return entry;
  };
  const directory = new Uint8Array(sectorSize);
  directory.set(dirEntry("Root Entry", 5, 1, 0xffffffff, 0xffffffff, 0xfffffffe, 0), 0);
  directory.set(dirEntry("FileHeader", 2, 0xffffffff, 0xffffffff, 2, starts.FileHeader!, sizes.FileHeader!), 128);
  directory.set(dirEntry("BodyText", 1, 3, 0xffffffff, 0xffffffff, 0xfffffffe, 0), 256);
  directory.set(dirEntry("Section0", 2, 0xffffffff, 0xffffffff, 0xffffffff, starts["BodyText/Section0"]!, sizes["BodyText/Section0"]!), 384);
  const total = sectorSize * (3 + dataSectors.length);
  const out = new Uint8Array(total);
  out.set(header, 0);
  out.set(fatSector, sectorSize);
  out.set(directory, sectorSize * 2);
  dataSectors.forEach((sector, i) => out.set(sector, sectorSize * (3 + i)));
  return out;
}
