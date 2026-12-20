import 'dart:typed_data';

/// OLE Compound File 에서 이름 붙은 스트림을 읽는다. 형식이 아니면 null.
class OleReader {
  OleReader._(this._bytes, this._sectorSize, this._miniSectorSize, this._fat, this._miniFat, this._entries, this._miniStream);

  final Uint8List _bytes; // _bytes
  final int _sectorSize; // _sectorSize
  final int _miniSectorSize; // _miniSectorSize
  final List<int> _fat; // _fat
  final List<int> _miniFat; // _miniFat
  final List<_OleEntry> _entries; // _entries
  final Uint8List _miniStream; // _miniStream

  static const _magic = [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1];
  static const _free = 0xFFFFFFFF;
  static const _difSect = 0xFFFFFFFC;

  /// [bytes] 가 OLE 이면 리더를 만든다.
  static OleReader? parse(List<int> bytes) {
    if (bytes.length < 512) return null;
    for (var i = 0; i < _magic.length; i++) {
      if (bytes[i] != _magic[i]) return null;
    }
    final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    final sectorShift = _u16(data, 0x1E);
    final miniShift = _u16(data, 0x20);
    if (sectorShift < 7 || sectorShift > 12 || miniShift < 4 || miniShift > 12) return null;
    final sectorSize = 1 << sectorShift;
    final miniSectorSize = 1 << miniShift;
    if (data.length < sectorSize) return null;

    final fatCount = _u32(data, 0x2C);
    final dirStart = _u32(data, 0x30);
    final miniCutoff = _u32(data, 0x38);
    final miniFatStart = _u32(data, 0x3C);
    final miniFatCount = _u32(data, 0x40);
    final difatStart = _u32(data, 0x44);
    final difatCount = _u32(data, 0x48);

    final difat = <int>[];
    for (var i = 0; i < 109; i++) {
      difat.add(_u32(data, 0x4C + i * 4));
    }
    var difatSector = difatStart;
    for (var n = 0; n < difatCount && difatSector < _difSect; n++) {
      final sector = _sector(data, sectorSize, difatSector);
      if (sector == null) return null;
      final entries = (sectorSize ~/ 4) - 1;
      for (var i = 0; i < entries; i++) {
        difat.add(_u32(sector, i * 4));
      }
      difatSector = _u32(sector, sectorSize - 4);
    }

    final fat = <int>[];
    var seenFat = 0;
    for (final fatSector in difat) {
      if (fatSector >= _difSect) continue;
      final sector = _sector(data, sectorSize, fatSector);
      if (sector == null) return null;
      for (var i = 0; i < sectorSize; i += 4) {
        fat.add(_u32(sector, i));
      }
      seenFat++;
      if (seenFat >= fatCount && fatCount > 0) break;
    }
    if (fat.isEmpty) return null;

    final dirBytes = _readChain(data, sectorSize, fat, dirStart, maxBytes: data.length);
    if (dirBytes == null || dirBytes.length < 128) return null;
    final entries = <_OleEntry>[];
    for (var offset = 0; offset + 128 <= dirBytes.length; offset += 128) {
      entries.add(_OleEntry.parse(dirBytes, offset));
    }
    if (entries.isEmpty || entries.first.type != 5) return null;

    final miniFat = <int>[];
    if (miniFatCount > 0 && miniFatStart < _difSect) {
      final miniFatBytes = _readChain(data, sectorSize, fat, miniFatStart, maxBytes: miniFatCount * sectorSize);
      if (miniFatBytes != null) {
        for (var i = 0; i + 4 <= miniFatBytes.length; i += 4) {
          miniFat.add(_u32(miniFatBytes, i));
        }
      }
    }

    final root = entries.first;
    final miniStream = root.start < _difSect
        ? (_readChain(data, sectorSize, fat, root.start, maxBytes: root.size) ?? Uint8List(0))
        : Uint8List(0);

    return OleReader._(data, sectorSize, miniSectorSize, fat, miniFat, entries, miniStream).._miniCutoff = miniCutoff;
  }

  int _miniCutoff = 4096; // _miniCutoff

  /// [path] 는 `FileHeader` 또는 `BodyText/Section0` 처럼 저장소/스트림 이름이다.
  Uint8List? stream(String path) {
    final parts = path.split('/');
    var current = 0;
    for (var i = 0; i < parts.length; i++) {
      final child = _findChild(current, parts[i]);
      if (child == null) return null;
      current = child;
    }
    final entry = _entries[current];
    if (entry.type != 2) return null;
    if (entry.size < _miniCutoff) {
      return _readMini(entry.start, entry.size);
    }
    return _readChain(_bytes, _sectorSize, _fat, entry.start, maxBytes: entry.size);
  }

  int? _findChild(int storageIndex, String name) {
    final start = _entries[storageIndex].child;
    if (start >= _entries.length || start == _free) return null;
    final stack = <int>[start];
    final seen = <int>{};
    while (stack.isNotEmpty) {
      final index = stack.removeLast();
      if (index >= _entries.length || !seen.add(index)) continue;
      final entry = _entries[index];
      if (entry.name == name) return index;
      if (entry.left < _entries.length && entry.left != _free) stack.add(entry.left);
      if (entry.right < _entries.length && entry.right != _free) stack.add(entry.right);
    }
    return null;
  }

  Uint8List? _readMini(int start, int size) {
    if (size <= 0) return Uint8List(0);
    final out = BytesBuilder(copy: false);
    var sector = start;
    var remaining = size;
    final seen = <int>{};
    while (remaining > 0 && sector < _difSect) {
      if (!seen.add(sector)) return null;
      final offset = sector * _miniSectorSize;
      if (offset >= _miniStream.length) return null;
      final take = remaining < _miniSectorSize ? remaining : _miniSectorSize;
      final end = (offset + take).clamp(0, _miniStream.length);
      out.add(_miniStream.sublist(offset, end));
      remaining -= take;
      if (sector >= _miniFat.length) break;
      sector = _miniFat[sector];
    }
    final bytes = out.takeBytes();
    if (bytes.length < size) return null;
    return bytes.length == size ? bytes : bytes.sublist(0, size);
  }
}

class _OleEntry {
  const _OleEntry({
    required this.name,
    required this.type,
    required this.left,
    required this.right,
    required this.child,
    required this.start,
    required this.size,
  });

  final String name; // name
  final int type; // type
  final int left; // left
  final int right; // right
  final int child; // child
  final int start; // start
  final int size; // size

  factory _OleEntry.parse(Uint8List data, int offset) {
    final nameLen = data[offset + 64] | (data[offset + 65] << 8);
    final chars = <int>[];
    final maxChars = ((nameLen ~/ 2) - 1).clamp(0, 32);
    for (var i = 0; i < maxChars; i++) {
      chars.add(data[offset + i * 2] | (data[offset + i * 2 + 1] << 8));
    }
    final sizeLow = _u32(data, offset + 120);
    return _OleEntry(
      name: String.fromCharCodes(chars),
      type: data[offset + 66],
      left: _u32(data, offset + 68),
      right: _u32(data, offset + 72),
      child: _u32(data, offset + 76),
      start: _u32(data, offset + 116),
      size: sizeLow,
    );
  }
}

Uint8List? _sector(Uint8List data, int sectorSize, int index) {
  final start = 512 + index * sectorSize;
  final end = start + sectorSize;
  if (index < 0 || start < 512 || end > data.length) return null;
  return data.sublist(start, end);
}

Uint8List? _readChain(Uint8List data, int sectorSize, List<int> fat, int start, {required int maxBytes}) {
  if (start >= OleReader._difSect) return Uint8List(0);
  final out = BytesBuilder(copy: false);
  var sector = start;
  final seen = <int>{};
  while (sector < OleReader._difSect) {
    if (!seen.add(sector) || sector >= fat.length) return null;
    final chunk = _sector(data, sectorSize, sector);
    if (chunk == null) return null;
    out.add(chunk);
    if (out.length >= maxBytes && maxBytes > 0) break;
    sector = fat[sector];
  }
  final bytes = out.takeBytes();
  if (maxBytes > 0 && bytes.length > maxBytes) return bytes.sublist(0, maxBytes);
  return bytes;
}

int _u16(Uint8List data, int offset) => data[offset] | (data[offset + 1] << 8);

int _u32(Uint8List data, int offset) =>
    data[offset] | (data[offset + 1] << 8) | (data[offset + 2] << 16) | (data[offset + 3] << 24);
