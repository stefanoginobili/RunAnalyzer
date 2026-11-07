import 'dart:convert';
import 'dart:typed_data';

import 'fit_field_scaling.dart';

class FitFieldDef {
  final int fieldNum;
  final int size;
  final int baseType;

  const FitFieldDef({
    required this.fieldNum,
    required this.size,
    required this.baseType,
  });
}

class FitDevFieldDef {
  final int fieldNum;
  final int size;
  final int devDataIndex;

  const FitDevFieldDef({
    required this.fieldNum,
    required this.size,
    required this.devDataIndex,
  });
}

class FitMessageDef {
  final int globalMsgNum;
  final bool isBigEndian;
  final List<FitFieldDef> fields;
  final List<FitDevFieldDef> devFields;

  const FitMessageDef({
    required this.globalMsgNum,
    required this.isBigEndian,
    required this.fields,
    this.devFields = const [],
  });
}

class FitDecodedMessage {
  final int globalMsgNum;
  final Map<int, dynamic> fields;

  const FitDecodedMessage({
    required this.globalMsgNum,
    required this.fields,
  });
}

class FitDecodingException implements Exception {
  final String message;
  const FitDecodingException(this.message);

  @override
  String toString() => 'FitDecodingException: $message';
}

class FitBinaryDecoder {
  final Uint8List _bytes;
  late final ByteData _data;

  FitBinaryDecoder(this._bytes) {
    _data = ByteData.sublistView(_bytes);
  }

  List<FitDecodedMessage> decode() {
    if (_bytes.length < 12) {
      throw const FitDecodingException('Input buffer too small to contain a valid FIT header (< 12 bytes)');
    }

    final messages = <FitDecodedMessage>[];
    int offset = 0;

    // FIT files can be chained (multiple file headers and data blocks)
    while (offset + 12 <= _bytes.length) {
      final headerSize = _bytes[offset];
      if (headerSize != 12 && headerSize != 14) {
        // Not a standard FIT header; stop or break
        break;
      }
      if (offset + headerSize > _bytes.length) {
        break;
      }

      // Check ASCII ".FIT" magic bytes at offset + 8..11
      if (_bytes[offset + 8] != 0x2E || // '.'
          _bytes[offset + 9] != 0x46 || // 'F'
          _bytes[offset + 10] != 0x49 || // 'I'
          _bytes[offset + 11] != 0x54) { // 'T'
        if (messages.isEmpty) {
          throw const FitDecodingException('Invalid FIT header magic: missing ".FIT" signature');
        }
        break;
      }

      final dataSize = _data.getUint32(offset + 4, Endian.little);
      final dataEnd = offset + headerSize + dataSize;
      final blockEnd = dataEnd <= _bytes.length ? dataEnd : _bytes.length;

      offset += headerSize;

      final definitions = <int, FitMessageDef>{};
      int lastTimestamp = 0;

      while (offset < blockEnd) {
        final headerByte = _bytes[offset++];
        final isCompressedTimestamp = (headerByte & 0x80) != 0;

        if (isCompressedTimestamp) {
          final localMsgType = (headerByte >> 5) & 0x03;
          final timeOffset = headerByte & 0x1F;
          lastTimestamp = (lastTimestamp & ~0x1F) + timeOffset;

          final def = definitions[localMsgType];
          if (def == null) {
            // Cannot decode without definition; skip remaining data block
            break;
          }

          final fields = <int, dynamic>{
            253: lastTimestamp, // synthesized timestamp field #253
          };

          offset = _readDataFields(offset, def, fields);
          messages.add(FitDecodedMessage(globalMsgNum: def.globalMsgNum, fields: fields));
        } else {
          final isDefinition = (headerByte & 0x40) != 0;
          final hasDevData = (headerByte & 0x20) != 0;
          final localMsgType = headerByte & 0x0F;

          if (isDefinition) {
            if (offset + 5 > blockEnd) break;
            offset++; // reserved byte
            final isBigEndian = _bytes[offset++] == 1;
            final endian = isBigEndian ? Endian.big : Endian.little;
            final globalMsgNum = _data.getUint16(offset, endian);
            offset += 2;
            final numFields = _bytes[offset++];

            final fieldDefs = <FitFieldDef>[];
            for (int i = 0; i < numFields; i++) {
              if (offset + 3 > blockEnd) break;
              final fieldNum = _bytes[offset++];
              final size = _bytes[offset++];
              final baseType = _bytes[offset++];
              fieldDefs.add(FitFieldDef(fieldNum: fieldNum, size: size, baseType: baseType));
            }

            final devFieldDefs = <FitDevFieldDef>[];
            if (hasDevData) {
              if (offset < blockEnd) {
                final numDevFields = _bytes[offset++];
                for (int i = 0; i < numDevFields; i++) {
                  if (offset + 3 > blockEnd) break;
                  final fieldNum = _bytes[offset++];
                  final size = _bytes[offset++];
                  final devIdx = _bytes[offset++];
                  devFieldDefs.add(FitDevFieldDef(fieldNum: fieldNum, size: size, devDataIndex: devIdx));
                }
              }
            }

            definitions[localMsgType] = FitMessageDef(
              globalMsgNum: globalMsgNum,
              isBigEndian: isBigEndian,
              fields: fieldDefs,
              devFields: devFieldDefs,
            );
          } else {
            // Data message
            final def = definitions[localMsgType];
            if (def == null) {
              // Unknown definition, cannot proceed in this block
              break;
            }

            final fields = <int, dynamic>{};
            offset = _readDataFields(offset, def, fields);

            if (fields.containsKey(253) && fields[253] is int) {
              lastTimestamp = fields[253] as int;
            }

            messages.add(FitDecodedMessage(globalMsgNum: def.globalMsgNum, fields: fields));
          }
        }
      }

      // Skip optional 2-byte CRC if present at the end of data block
      if (dataEnd + 2 <= _bytes.length) {
        offset = dataEnd + 2;
      } else {
        offset = blockEnd;
      }
    }

    return messages;
  }

  int _readDataFields(int startOffset, FitMessageDef def, Map<int, dynamic> outFields) {
    int curOffset = startOffset;
    final endian = def.isBigEndian ? Endian.big : Endian.little;

    for (final fieldDef in def.fields) {
      if (curOffset + fieldDef.size > _bytes.length) {
        break;
      }

      final value = _readFieldValue(curOffset, fieldDef.size, fieldDef.baseType, endian);
      curOffset += fieldDef.size;

      if (value != null && !FitFieldScaling.isInvalidSentinel(fieldDef.baseType, value)) {
        outFields[fieldDef.fieldNum] = value;
      }
    }

    // Skip developer fields bytes
    for (final devDef in def.devFields) {
      curOffset += devDef.size;
    }

    return curOffset;
  }

  dynamic _readFieldValue(int offset, int size, int baseType, Endian endian) {
    if (offset + size > _bytes.length) return null;

    // String type (FIT baseType 7)
    if (baseType == 7 || (baseType & 0x1F) == 7) {
      final strBytes = _bytes.sublist(offset, offset + size);
      final nullIdx = strBytes.indexOf(0);
      final validBytes = nullIdx >= 0 ? strBytes.sublist(0, nullIdx) : strBytes;
      if (validBytes.isEmpty) return null;
      try {
        return utf8.decode(validBytes, allowMalformed: true).trim();
      } catch (_) {
        return ascii.decode(validBytes, allowInvalid: true).trim();
      }
    }

    switch (size) {
      case 1:
        if (baseType == 1) { // sint8
          return _data.getInt8(offset);
        } else { // uint8, enum, byte, etc.
          return _bytes[offset];
        }
      case 2:
        if (baseType == 131) { // sint16 (0x83)
          return _data.getInt16(offset, endian);
        } else { // uint16 (132 / 0x84), uint16z (139 / 0x8B)
          return _data.getUint16(offset, endian);
        }
      case 4:
        if (baseType == 136) { // float32 (0x88)
          return _data.getFloat32(offset, endian);
        } else if (baseType == 133) { // sint32 (0x85)
          return _data.getInt32(offset, endian);
        } else { // uint32 (134 / 0x86), uint32z (140 / 0x8C)
          return _data.getUint32(offset, endian);
        }
      case 8:
        if (baseType == 137) { // float64 (0x89)
          return _data.getFloat64(offset, endian);
        } else {
          // Avoid getUint64 / getInt64 which throw UnsupportedError on Dart Web JS compilation
          final lo = _data.getUint32(endian == Endian.little ? offset : offset + 4, endian);
          final hi = _data.getUint32(endian == Endian.little ? offset + 4 : offset, endian);
          return (hi * 4294967296) + lo;
        }
      default:
        // Multi-byte array field (e.g., HRV RR intervals array of uint16 / sint16 / uint32)
        if (baseType == 132 || baseType == 139) { // array of uint16 / uint16z
          final count = size ~/ 2;
          final values = <int>[];
          for (int i = 0; i < count; i++) {
            final v = _data.getUint16(offset + i * 2, endian);
            if (!FitFieldScaling.isInvalidSentinel(baseType, v)) {
              values.add(v);
            }
          }
          return values;
        } else if (baseType == 131) { // array of sint16
          final count = size ~/ 2;
          final values = <int>[];
          for (int i = 0; i < count; i++) {
            final v = _data.getInt16(offset + i * 2, endian);
            if (!FitFieldScaling.isInvalidSentinel(baseType, v)) {
              values.add(v);
            }
          }
          return values;
        } else if (size > 1 && (baseType == 2 || baseType == 13 || baseType == 0 || baseType == 10)) {
          return _bytes.sublist(offset, offset + size);
        }
        return null;
    }
  }
}
