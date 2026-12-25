import { inflateSync, inflateRawSync } from "node:zlib";
import { extractHwpText } from "./hwp-text";

interface PdfObject {
  id: number; // 객체 번호
  dict: string; // 객체 사전
  stream?: Uint8Array; // 디코드된 스트림
}

const FONT_NAME = "[A-Za-z][A-Za-z0-9._+-]*";

function latin1(bytes: Uint8Array): string {
  return Buffer.from(bytes).toString("latin1");
}

function inflate(bytes: Uint8Array): Uint8Array | null {
  try {
    return inflateSync(bytes);
  } catch {
    try {
      return inflateRawSync(bytes);
    } catch {
      return null;
    }
  }
}

function utf16be(bytes: number[]): string {
  let out = "";
  for (let i = 0; i + 1 < bytes.length; i += 2) {
    out += String.fromCharCode((bytes[i]! << 8) | bytes[i + 1]!);
  }
  return out;
}

function utf16Hex(hex: string): string {
  const clean = hex.replace(/\s+/g, "");
  const bytes: number[] = [];
  for (let i = 0; i + 1 < clean.length; i += 2) {
    bytes.push(Number.parseInt(clean.slice(i, i + 2), 16));
  }
  if (bytes.length >= 2 && bytes[0] === 0xfe && bytes[1] === 0xff) return utf16be(bytes.slice(2));
  return utf16be(bytes);
}

function pdfLiteral(raw: string): string {
  const codes: number[] = [];
  for (let i = 0; i < raw.length; i++) {
    const c = raw.charCodeAt(i);
    if (c !== 92) {
      codes.push(c);
      continue;
    }
    if (i + 1 >= raw.length) break;
    const next = raw.charCodeAt(++i);
    if (next === 110) codes.push(10);
    else if (next === 114) codes.push(13);
    else if (next === 116) codes.push(9);
    else codes.push(next);
  }
  if (codes.length >= 2 && codes[0] === 0xfe && codes[1] === 0xff) return utf16be(codes.slice(2));
  return Buffer.from(codes).toString("latin1");
}

function pdfHex(raw: string, cmap: Map<number, string>): string {
  const hex = raw.replace(/\s+/g, "");
  if (!hex || hex.length % 2 === 1) return "";
  const bytes: number[] = [];
  for (let i = 0; i < hex.length; i += 2) bytes.push(Number.parseInt(hex.slice(i, i + 2), 16));
  if (bytes.length >= 2 && bytes[0] === 0xfe && bytes[1] === 0xff) return utf16be(bytes.slice(2));
  if (cmap.size > 0) {
    let mapped = "";
    const width = hex.length % 4 === 0 ? 2 : 1;
    for (let i = 0; i < bytes.length; i += width) {
      const code = width === 2 ? ((bytes[i]! << 8) | bytes[i + 1]!) : bytes[i]!;
      mapped += cmap.get(code) ?? "";
    }
    return mapped;
  }
  return "";
}

function parseCmap(stream: Uint8Array): Map<number, string> {
  const cmap = new Map<number, string>();
  const text = latin1(stream);
  for (const block of text.matchAll(/beginbfchar([\s\S]*?)endbfchar/g)) {
    for (const pair of block[1]!.matchAll(/<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>/g)) {
      cmap.set(Number.parseInt(pair[1]!, 16), utf16Hex(pair[2]!));
    }
  }
  for (const block of text.matchAll(/beginbfrange([\s\S]*?)endbfrange/g)) {
    for (const triple of block[1]!.matchAll(/<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>/g)) {
      const start = Number.parseInt(triple[1]!, 16);
      const end = Number.parseInt(triple[2]!, 16);
      let dest = Number.parseInt(triple[3]!, 16);
      for (let code = start; code <= end && code - start < 2048; code++) {
        cmap.set(code, String.fromCharCode(dest));
        dest++;
      }
    }
  }
  return cmap;
}

function dictAfter(source: string, key: string): string | null {
  const at = source.indexOf(key);
  if (at < 0) return null;
  const rest = source.slice(at + key.length).trimStart();
  if (rest.startsWith("<<")) {
    let depth = 0;
    for (let i = 0; i < rest.length - 1; i++) {
      if (rest[i] === "<" && rest[i + 1] === "<") {
        depth++;
        i++;
      } else if (rest[i] === ">" && rest[i + 1] === ">") {
        depth--;
        i++;
        if (depth === 0) return rest.slice(2, i - 1);
      }
    }
    return rest;
  }
  return rest;
}

function fontsFromDict(dict: string, objects: Map<number, PdfObject>): Map<string, number> {
  let source = dict;
  const resourcesRef = /\/Resources\s+(\d+)\s+0\s+R/.exec(dict);
  if (resourcesRef) source = objects.get(Number(resourcesRef[1]))?.dict ?? dict;
  const fonts = new Map<string, number>();
  const fontBlock = dictAfter(source, "/Font");
  if (fontBlock == null) return fonts;
  let fontSource = fontBlock;
  const fontRef = /^(\d+)\s+0\s+R/.exec(fontBlock.trim());
  if (fontRef) fontSource = objects.get(Number(fontRef[1]))?.dict ?? fontBlock;
  for (const font of fontSource.matchAll(new RegExp(`/(${FONT_NAME})\\s+(\\d+)\\s+0\\s+R`, "g"))) {
    fonts.set(font[1]!, Number(font[2]));
  }
  return fonts;
}

function contentIds(dict: string): number[] {
  const ids: number[] = [];
  const array = /\/Contents\s*\[([\s\S]*?)\]/.exec(dict);
  if (array) {
    for (const match of array[1]!.matchAll(/(\d+)\s+0\s+R/g)) ids.push(Number(match[1]));
    return ids;
  }
  const single = /\/Contents\s+(\d+)\s+0\s+R/.exec(dict);
  if (single) ids.push(Number(single[1]));
  return ids;
}

function contentFontMaps(objects: Map<number, PdfObject>): Map<number, Map<string, number>> {
  const mapped = new Map<number, Map<string, number>>();
  for (const object of objects.values()) {
    const dict = object.dict;
    const isPage = dict.includes("/Type /Page") || dict.includes("/Type/Page");
    const isForm = dict.includes("/Subtype /Form") || dict.includes("/Subtype/Form");
    if (!isPage && !isForm) continue;
    const fonts = fontsFromDict(dict, objects);
    if (fonts.size === 0) continue;
    if (isForm) mapped.set(object.id, fonts);
    for (const id of contentIds(dict)) mapped.set(id, fonts);
  }
  return mapped;
}

function isContentStream(dict: string, stream: Uint8Array): boolean {
  if (dict.includes("/ObjStm") || dict.includes("/Image") || dict.includes("/Length1")) return false;
  const text = latin1(stream);
  if (text.includes("begincmap") || text.includes("beginbfchar")) return false;
  return text.includes("BT") && (text.includes("Tj") || text.includes("TJ")) && (text.includes("Tf") || text.includes("Tm"));
}

function contentText(stream: Uint8Array, fontNames: Map<string, number>, cmaps: Map<number, Map<number, string>>): string {
  const text = latin1(stream);
  let out = "";
  let current = new Map<number, string>();
  const token = new RegExp(`/(${FONT_NAME})\\s+[\\d.]+\\s+Tf|\\((?:\\\\.|[^\\\\)])*\\)|<[0-9A-Fa-f\\s]+>|\\[(?:[^\\]]*)\\]\\s*TJ`, "g");
  for (const match of text.matchAll(token)) {
    const value = match[0]!;
    if (value.startsWith("/")) {
      const fontId = fontNames.get(match[1]!);
      current = fontId == null ? new Map() : (cmaps.get(fontId) ?? new Map());
      continue;
    }
    if (value.startsWith("(")) {
      out += pdfLiteral(value.slice(1, -1));
    } else if (value.startsWith("<") && !value.startsWith("<<")) {
      out += pdfHex(value.slice(1, -1), current);
    } else if (value.startsWith("[")) {
      const inner = value.slice(1, value.lastIndexOf("]"));
      for (const piece of inner.matchAll(/\((?:\\.|[^\\)])*\)|<[0-9A-Fa-f\s]+>/g)) {
        const item = piece[0]!;
        if (item.startsWith("(")) out += pdfLiteral(item.slice(1, -1));
        else out += pdfHex(item.slice(1, -1), current);
      }
    }
    out += " ";
  }
  return out;
}

function readObjectStream(stream: Uint8Array, dict: string, objects: Map<number, PdfObject>): void {
  const n = Number(/\/N\s+(\d+)/.exec(dict)?.[1] ?? 0);
  const first = Number(/\/First\s+(\d+)/.exec(dict)?.[1] ?? 0);
  if (n <= 0 || first <= 0 || first >= stream.length) return;
  const text = latin1(stream);
  const header = text.slice(0, first).trim().split(/\s+/);
  for (let i = 0; i < n && i * 2 + 1 < header.length; i++) {
    const id = Number(header[i * 2]);
    const offset = Number(header[i * 2 + 1]);
    if (!Number.isFinite(id) || !Number.isFinite(offset)) continue;
    const start = first + offset;
    const nextOffset = i + 1 < n && i * 2 + 3 < header.length ? Number(header[i * 2 + 3]) : null;
    const end = nextOffset == null ? text.length : first + nextOffset;
    if (start < 0 || start >= text.length) continue;
    if (!objects.has(id)) objects.set(id, { id, dict: text.slice(start, Math.max(start, Math.min(end, text.length))) });
  }
}

function parseObjects(bytes: Uint8Array): Map<number, PdfObject> {
  const latin = latin1(bytes);
  const objects = new Map<number, PdfObject>();
  const header = /(\d+)\s+0\s+obj/g;
  for (const match of latin.matchAll(header)) {
    const id = Number(match[1]);
    const start = match.index! + match[0].length;
    const end = latin.indexOf("endobj", start);
    if (end < 0) continue;
    const body = latin.slice(start, end);
    const streamAt = body.indexOf("stream");
    let dict = body;
    let stream: Uint8Array | undefined;
    if (streamAt >= 0) {
      dict = body.slice(0, streamAt);
      let dataAt = start + streamAt + 6;
      if (dataAt < bytes.length && bytes[dataAt] === 13) dataAt++;
      if (dataAt < bytes.length && bytes[dataAt] === 10) dataAt++;
      const endAt = latin.indexOf("endstream", dataAt);
      if (endAt > dataAt) {
        let rawEnd = endAt;
        if (rawEnd > dataAt && bytes[rawEnd - 1] === 10) rawEnd--;
        if (rawEnd > dataAt && bytes[rawEnd - 1] === 13) rawEnd--;
        stream = bytes.subarray(dataAt, Math.max(dataAt, rawEnd));
        if (dict.includes("/FlateDecode")) stream = inflate(stream) ?? stream;
      }
    }
    objects.set(id, { id, dict, stream });
    if (stream && dict.includes("/ObjStm")) readObjectStream(stream, dict, objects);
  }
  return objects;
}

function fallbackText(bytes: Uint8Array): string | null {
  const objects = parseObjects(bytes);
  const parts: string[] = [];
  for (const object of objects.values()) {
    const stream = object.stream;
    if (!stream || !isContentStream(object.dict, stream)) continue;
    const text = latin1(stream);
    for (const match of text.matchAll(/\((?:\\.|[^\\)])*\)/g)) {
      parts.push(pdfLiteral(match[0]!.slice(1, -1)));
    }
    for (const match of text.matchAll(/<FEFF[0-9A-Fa-f]+>/g)) {
      parts.push(pdfHex(match[0]!.slice(1, -1), new Map()));
    }
  }
  const joined = parts.join(" ").replace(/\s+/g, " ").trim();
  return joined || null;
}

/** PDF 공개 첨부에서 본문 글자를 꺼낸다. 실패하면 null. */
export function extractPdfText(bytes: Uint8Array): string | null {
  if (bytes.length < 8) return null;
  if (latin1(bytes.subarray(0, 5)) !== "%PDF-") return null;

  const objects = parseObjects(bytes);
  const cmaps = new Map<number, Map<number, string>>();
  for (const object of objects.values()) {
    const toUnicode = /\/ToUnicode\s+(\d+)\s+0\s+R/.exec(object.dict);
    if (!toUnicode) continue;
    const cmapStream = objects.get(Number(toUnicode[1]))?.stream;
    if (!cmapStream) continue;
    cmaps.set(object.id, parseCmap(cmapStream));
  }

  const globalFonts = new Map<string, number>();
  for (const object of objects.values()) {
    for (const [name, id] of fontsFromDict(object.dict, objects)) globalFonts.set(name, id);
  }
  const contentFonts = contentFontMaps(objects);

  const parts: string[] = [];
  for (const object of objects.values()) {
    const stream = object.stream;
    if (!stream || !isContentStream(object.dict, stream)) continue;
    const text = contentText(stream, contentFonts.get(object.id) ?? globalFonts, cmaps);
    if (text.trim()) parts.push(text);
  }
  const joined = parts.join(" ").replace(/\s+/g, " ").trim();
  if (!joined) return fallbackText(bytes);
  return joined;
}

/** 공고 첨부(PDF·HWP·HWPX)에서 본문 글자를 꺼낸다. 알 수 없는 형식이면 null. */
export function extractDocumentText(bytes: Uint8Array, filename?: string): string | null {
  if (bytes.length >= 4 && bytes[0] === 0x25 && bytes[1] === 0x50 && bytes[2] === 0x44 && bytes[3] === 0x46) {
    return extractPdfText(bytes);
  }
  if (bytes.length >= 4 && bytes[0] === 0xd0 && bytes[1] === 0xcf && bytes[2] === 0x11 && bytes[3] === 0xe0) {
    return extractHwpText(bytes);
  }
  if (bytes.length >= 2 && bytes[0] === 0x50 && bytes[1] === 0x4b) {
    return extractHwpText(bytes);
  }
  const lower = (filename ?? "").replace(/\s*\([\d,]+\s*bytes?\)\s*$/i, "").trim().toLowerCase();
  if (lower.endsWith(".pdf")) return extractPdfText(bytes);
  if (lower.endsWith(".hwp") || lower.endsWith(".hwpx")) return extractHwpText(bytes);
  return null;
}
