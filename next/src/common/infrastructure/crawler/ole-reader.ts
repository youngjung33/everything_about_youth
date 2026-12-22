const MAGIC = [0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1];
const FREE = 0xffffffff;
const DIFSECT = 0xfffffffc;

interface OleEntry {
  name: string; // 디렉터리 이름
  type: number; // 1 저장소, 2 스트림, 5 루트
  left: number; // 왼쪽 형제
  right: number; // 오른쪽 형제
  child: number; // 첫 자식
  start: number; // 시작 섹터
  size: number; // 스트림 크기
}

/** OLE Compound File 에서 이름 붙은 스트림을 읽는다. */
export class OleReader {
  private miniCutoff = 4096; // 미니 스트림 기준 크기

  private constructor(
    private readonly bytes: Uint8Array,
    private readonly sectorSize: number,
    private readonly miniSectorSize: number,
    private readonly fat: number[],
    private readonly miniFat: number[],
    private readonly entries: OleEntry[],
    private readonly miniStream: Uint8Array,
  ) {}

  /** bytes 가 OLE 이면 리더를 만든다. */
  static parse(bytes: Uint8Array): OleReader | null {
    if (bytes.length < 512) return null;
    for (let i = 0; i < MAGIC.length; i++) {
      if (bytes[i] !== MAGIC[i]) return null;
    }
    const sectorShift = u16(bytes, 0x1e);
    const miniShift = u16(bytes, 0x20);
    if (sectorShift < 7 || sectorShift > 12 || miniShift < 4 || miniShift > 12) return null;
    const sectorSize = 1 << sectorShift;
    const miniSectorSize = 1 << miniShift;
    if (bytes.length < sectorSize) return null;

    const fatCount = u32(bytes, 0x2c);
    const dirStart = u32(bytes, 0x30);
    const miniCutoff = u32(bytes, 0x38);
    const miniFatStart = u32(bytes, 0x3c);
    const miniFatCount = u32(bytes, 0x40);
    const difatStart = u32(bytes, 0x44);
    const difatCount = u32(bytes, 0x48);

    const difat: number[] = [];
    for (let i = 0; i < 109; i++) difat.push(u32(bytes, 0x4c + i * 4));
    let difatSector = difatStart;
    for (let n = 0; n < difatCount && difatSector < DIFSECT; n++) {
      const sector = readSector(bytes, sectorSize, difatSector);
      if (!sector) return null;
      const entries = sectorSize / 4 - 1;
      for (let i = 0; i < entries; i++) difat.push(u32(sector, i * 4));
      difatSector = u32(sector, sectorSize - 4);
    }

    const fat: number[] = [];
    let seenFat = 0;
    for (const fatSector of difat) {
      if (fatSector >= DIFSECT) continue;
      const sector = readSector(bytes, sectorSize, fatSector);
      if (!sector) return null;
      for (let i = 0; i < sectorSize; i += 4) fat.push(u32(sector, i));
      seenFat++;
      if (seenFat >= fatCount && fatCount > 0) break;
    }
    if (fat.length === 0) return null;

    const dirBytes = readChain(bytes, sectorSize, fat, dirStart, bytes.length);
    if (!dirBytes || dirBytes.length < 128) return null;
    const entries: OleEntry[] = [];
    for (let offset = 0; offset + 128 <= dirBytes.length; offset += 128) {
      entries.push(parseEntry(dirBytes, offset));
    }
    if (entries.length === 0 || entries[0]!.type !== 5) return null;

    const miniFat: number[] = [];
    if (miniFatCount > 0 && miniFatStart < DIFSECT) {
      const miniFatBytes = readChain(bytes, sectorSize, fat, miniFatStart, miniFatCount * sectorSize);
      if (miniFatBytes) {
        for (let i = 0; i + 4 <= miniFatBytes.length; i += 4) miniFat.push(u32(miniFatBytes, i));
      }
    }

    const root = entries[0]!;
    const miniStream = root.start < DIFSECT ? (readChain(bytes, sectorSize, fat, root.start, root.size) ?? new Uint8Array()) : new Uint8Array();
    const reader = new OleReader(bytes, sectorSize, miniSectorSize, fat, miniFat, entries, miniStream);
    reader.miniCutoff = miniCutoff;
    return reader;
  }

  /** path 는 `FileHeader` 또는 `BodyText/Section0` 처럼 저장소/스트림 이름이다. */
  stream(path: string): Uint8Array | null {
    const parts = path.split("/");
    let current = 0;
    for (const part of parts) {
      const child = this.findChild(current, part);
      if (child == null) return null;
      current = child;
    }
    const entry = this.entries[current]!;
    if (entry.type !== 2) return null;
    if (entry.size < this.miniCutoff) return this.readMini(entry.start, entry.size);
    return readChain(this.bytes, this.sectorSize, this.fat, entry.start, entry.size);
  }

  private findChild(storageIndex: number, name: string): number | null {
    const start = this.entries[storageIndex]!.child;
    if (start >= this.entries.length || start === FREE) return null;
    const stack = [start];
    const seen = new Set<number>();
    while (stack.length > 0) {
      const index = stack.pop()!;
      if (index >= this.entries.length || seen.has(index)) continue;
      seen.add(index);
      const entry = this.entries[index]!;
      if (entry.name === name) return index;
      if (entry.left < this.entries.length && entry.left !== FREE) stack.push(entry.left);
      if (entry.right < this.entries.length && entry.right !== FREE) stack.push(entry.right);
    }
    return null;
  }

  private readMini(start: number, size: number): Uint8Array | null {
    if (size <= 0) return new Uint8Array();
    const out = new Uint8Array(size);
    let offsetOut = 0;
    let sector = start;
    let remaining = size;
    const seen = new Set<number>();
    while (remaining > 0 && sector < DIFSECT) {
      if (seen.has(sector)) return null;
      seen.add(sector);
      const offset = sector * this.miniSectorSize;
      if (offset >= this.miniStream.length) return null;
      const take = remaining < this.miniSectorSize ? remaining : this.miniSectorSize;
      const end = Math.min(offset + take, this.miniStream.length);
      out.set(this.miniStream.subarray(offset, end), offsetOut);
      offsetOut += end - offset;
      remaining -= take;
      if (sector >= this.miniFat.length) break;
      sector = this.miniFat[sector]!;
    }
    if (offsetOut < size) return null;
    return out;
  }
}

function parseEntry(data: Uint8Array, offset: number): OleEntry {
  const nameLen = data[offset + 64]! | (data[offset + 65]! << 8);
  const maxChars = Math.max(0, Math.min(32, Math.floor(nameLen / 2) - 1));
  let name = "";
  for (let i = 0; i < maxChars; i++) {
    name += String.fromCharCode(data[offset + i * 2]! | (data[offset + i * 2 + 1]! << 8));
  }
  return {
    name,
    type: data[offset + 66]!,
    left: u32(data, offset + 68),
    right: u32(data, offset + 72),
    child: u32(data, offset + 76),
    start: u32(data, offset + 116),
    size: u32(data, offset + 120),
  };
}

function readSector(data: Uint8Array, sectorSize: number, index: number): Uint8Array | null {
  const start = 512 + index * sectorSize;
  const end = start + sectorSize;
  if (index < 0 || start < 512 || end > data.length) return null;
  return data.subarray(start, end);
}

function readChain(data: Uint8Array, sectorSize: number, fat: number[], start: number, maxBytes: number): Uint8Array | null {
  if (start >= DIFSECT) return new Uint8Array();
  const chunks: Uint8Array[] = [];
  let length = 0;
  let sector = start;
  const seen = new Set<number>();
  while (sector < DIFSECT) {
    if (seen.has(sector) || sector >= fat.length) return null;
    seen.add(sector);
    const chunk = readSector(data, sectorSize, sector);
    if (!chunk) return null;
    chunks.push(chunk);
    length += chunk.length;
    if (length >= maxBytes && maxBytes > 0) break;
    sector = fat[sector]!;
  }
  const out = new Uint8Array(length);
  let offset = 0;
  for (const chunk of chunks) {
    out.set(chunk, offset);
    offset += chunk.length;
  }
  return maxBytes > 0 && out.length > maxBytes ? out.subarray(0, maxBytes) : out;
}

function u16(data: Uint8Array, offset: number): number {
  return data[offset]! | (data[offset + 1]! << 8);
}

function u32(data: Uint8Array, offset: number): number {
  return (data[offset]! | (data[offset + 1]! << 8) | (data[offset + 2]! << 16) | (data[offset + 3]! << 24)) >>> 0;
}
