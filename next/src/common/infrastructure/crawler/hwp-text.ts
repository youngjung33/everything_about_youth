import { inflateRawSync, inflateSync } from "node:zlib";
import { OleReader } from "./ole-reader";

/** HWP·HWPX 공개 첨부에서 본문 글자를 꺼낸다. 실패하면 null. */
export function extractHwpText(bytes: Uint8Array): string | null {
  if (bytes.length >= 2 && bytes[0] === 0x50 && bytes[1] === 0x4b) return hwpxText(bytes);
  const ole = OleReader.parse(bytes);
  if (!ole) return null;
  const header = ole.stream("FileHeader");
  if (!header || header.length < 40) return null;
  const signature = Buffer.from(header.subarray(0, 32)).toString("latin1");
  if (!signature.startsWith("HWP Document File")) return null;
  const flags = header[36]! | (header[37]! << 8) | (header[38]! << 16) | (header[39]! << 24);
  if ((flags & 0x02) !== 0) return null;
  const compressed = (flags & 0x01) !== 0;

  const texts: string[] = [];
  for (let i = 0; i < 32; i++) {
    const section = ole.stream(`BodyText/Section${i}`) ?? ole.stream(`Section${i}`);
    if (!section) {
      if (i === 0) continue;
      break;
    }
    const raw = compressed ? inflateRaw(section) : section;
    if (!raw) continue;
    const text = sectionText(raw);
    if (text) texts.push(text);
  }
  if (texts.length === 0) {
    const preview = ole.stream("PrvText");
    if (preview && preview.length >= 2) texts.push(utf16(preview));
  }
  const joined = texts.join(" ").replace(/\s+/g, " ").trim();
  return joined || null;
}

function hwpxText(bytes: Uint8Array): string | null {
  try {
    const files = unzip(bytes);
    const preview = files.get("Preview/PrvText.txt");
    if (preview) {
      const text = Buffer.from(preview).toString("utf8").trim();
      if (text) return text.replace(/\s+/g, " ");
    }
    const parts: string[] = [];
    for (const [name, content] of files) {
      const normalized = name.replace(/\\/g, "/");
      if (!normalized.includes("section") || !normalized.endsWith(".xml")) continue;
      parts.push(Buffer.from(content).toString("utf8").replace(/<[^>]+>/g, " "));
    }
    const joined = parts.join(" ").replace(/\s+/g, " ").trim();
    return joined || null;
  } catch {
    return null;
  }
}

function inflateRaw(bytes: Uint8Array): Uint8Array | null {
  try {
    return inflateRawSync(bytes);
  } catch {
    try {
      return inflateSync(bytes);
    } catch {
      return null;
    }
  }
}

function sectionText(data: Uint8Array): string {
  let out = "";
  let offset = 0;
  while (offset + 4 <= data.length) {
    const header = data[offset]! | (data[offset + 1]! << 8) | (data[offset + 2]! << 16) | (data[offset + 3]! << 24);
    offset += 4;
    const tag = header & 0x3ff;
    let size = (header >> 20) & 0xfff;
    if (size === 0xfff) {
      if (offset + 4 > data.length) break;
      size = data[offset]! | (data[offset + 1]! << 8) | (data[offset + 2]! << 16) | (data[offset + 3]! << 24);
      offset += 4;
    }
    if (size < 0 || offset + size > data.length) break;
    if (tag === 67) {
      out += paraText(data.subarray(offset, offset + size));
      out += " ";
    }
    offset += size;
  }
  return out;
}

function paraText(data: Uint8Array): string {
  const codes: number[] = [];
  let i = 0;
  while (i + 1 < data.length) {
    const unit = data[i]! | (data[i + 1]! << 8);
    i += 2;
    if (unit >= 32) {
      codes.push(unit);
      continue;
    }
    if (unit === 9 || unit === 10 || unit === 13) {
      codes.push(32);
      continue;
    }
    i += 14;
  }
  return String.fromCharCode(...codes);
}

function utf16(data: Uint8Array): string {
  const codes: number[] = [];
  for (let i = 0; i + 1 < data.length; i += 2) {
    const unit = data[i]! | (data[i + 1]! << 8);
    if (unit === 0) continue;
    codes.push(unit >= 32 || unit === 9 || unit === 10 || unit === 13 ? unit : 32);
  }
  return String.fromCharCode(...codes);
}

function unzip(bytes: Uint8Array): Map<string, Uint8Array> {
  const files = new Map<string, Uint8Array>();
  let offset = 0;
  while (offset + 30 <= bytes.length) {
    const sig = u32(bytes, offset);
    if (sig !== 0x04034b50) break;
    const method = u16(bytes, offset + 8);
    const compSize = u32(bytes, offset + 18);
    const nameLen = u16(bytes, offset + 26);
    const extraLen = u16(bytes, offset + 28);
    const name = Buffer.from(bytes.subarray(offset + 30, offset + 30 + nameLen)).toString("utf8");
    const dataStart = offset + 30 + nameLen + extraLen;
    const data = bytes.subarray(dataStart, dataStart + compSize);
    let content: Uint8Array = data;
    if (method === 8) content = inflateRawSync(data);
    else if (method !== 0) throw new Error("unsupported zip method");
    files.set(name, content);
    offset = dataStart + compSize;
  }
  return files;
}

function u16(data: Uint8Array, offset: number): number {
  return data[offset]! | (data[offset + 1]! << 8);
}

function u32(data: Uint8Array, offset: number): number {
  return (data[offset]! | (data[offset + 1]! << 8) | (data[offset + 2]! << 16) | (data[offset + 3]! << 24)) >>> 0;
}
