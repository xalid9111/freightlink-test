import 'dart:typed_data';

const startupVideoMaxBytes = 250 * 1024;

/// Validates the MP4 container, durations and AVC sample descriptions before
/// upload. Storage also enforces the MIME and byte limits.
void validateStartupVideo(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > startupVideoMaxBytes) {
    throw const FormatException('MP4 faylı maksimum 250 KiB olmalıdır.');
  }
  const invalid = FormatException('3–4 saniyəlik MP4/H.264 videosu seçin.');
  final data = ByteData.sublistView(bytes);
  final root = _Mp4Box(data, '', 0, bytes.length);
  final boxes = root.children().toList();
  if (boxes.isEmpty ||
      boxes.first.type != 'ftyp' ||
      !boxes.any((box) => box.type == 'mdat' && box.end > box.start)) {
    throw invalid;
  }
  final movie = root.child('moov');
  if (!movie.child('mvhd').validDuration) throw invalid;
  var video = false;
  for (final track in movie.children().where((box) => box.type == 'trak')) {
    final media = track.child('mdia');
    final handler = media.child('hdlr');
    if (handler.text(8) != 'vide') continue;
    if (!media.child('mdhd').validDuration) throw invalid;
    final table = media.child('minf').child('stbl');
    final descriptions = table.child('stsd');
    final entries = descriptions.children(skip: 8).toList();
    if (entries.isEmpty ||
        entries.length != descriptions.u32(4) ||
        entries.any((entry) {
          if (entry.type != 'avc1' && entry.type != 'avc3') return true;
          final config = entry.child('avcC', skip: 78);
          return config.end - config.start < 7 || config.u32(0) >> 24 != 1;
        }) ||
        table.child('stsz').u32(8) == 0) {
      throw invalid;
    }
    video = true;
  }
  if (!video) throw invalid;
}

class _Mp4Box {
  const _Mp4Box(this.data, this.type, this.start, this.end);
  final ByteData data;
  final String type;
  final int start;
  final int end;
  static const _invalid =
      FormatException('MP4/H.264 faylının strukturu etibarsızdır.');

  void _bounds(int offset, int size) {
    if (offset < 0 || start + offset + size > end) throw _invalid;
  }

  int u32(int offset) {
    _bounds(offset, 4);
    return data.getUint32(start + offset);
  }

  String text(int offset) {
    _bounds(offset, 4);
    return String.fromCharCodes(
        List.generate(4, (i) => data.getUint8(start + offset + i)));
  }

  Iterable<_Mp4Box> children({int skip = 0}) sync* {
    _bounds(skip, 0);
    for (var pos = start + skip; pos < end;) {
      final offset = pos - start;
      var size = u32(offset);
      var header = 8;
      if (size == 1) {
        if (u32(offset + 8) != 0) throw _invalid; // Entire file is <= 250 KiB.
        size = u32(offset + 12);
        header = 16;
      } else if (size == 0) {
        size = end - pos;
      }
      if (size < header || size > end - pos) throw _invalid;
      yield _Mp4Box(data, text(offset + 4), pos + header, pos + size);
      pos += size;
    }
  }

  _Mp4Box child(String name, {int skip = 0}) => children(skip: skip)
      .firstWhere((box) => box.type == name, orElse: () => throw _invalid);

  bool get validDuration {
    final version = u32(0) >> 24;
    if (version > 1) return false;
    final scale = u32(version == 0 ? 12 : 20);
    final ticks = version == 0 ? u32(16) : u32(24) * 4294967296 + u32(28);
    return scale > 0 && ticks >= 3 * scale && ticks <= 4 * scale;
  }
}
