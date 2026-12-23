import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:xml/xml.dart';

@immutable
class ParsedSpreadsheet {
  const ParsedSpreadsheet({
    required this.fileName,
    required this.formatLabel,
    required this.sheetName,
    required this.headers,
    required this.rows,
  });

  final String fileName;
  final String formatLabel;
  final String sheetName;
  final List<String> headers;
  final List<SpreadsheetRow> rows;
}

@immutable
class SpreadsheetRow {
  const SpreadsheetRow({
    required this.rowNumber,
    required this.cells,
  });

  final int rowNumber;
  final List<String> cells;
}

/// Safe `.xlsx` / `.csv` parser with zip-bomb and XXE/DOCTYPE protections.
/// Ported from Kotlin `core/spreadsheet/SpreadsheetParser.kt`.
abstract final class SpreadsheetParser {
  static const int maxFileSizeBytes = 5 * 1024 * 1024; // 5 MB
  static const int maxUncompressedXmlBytes = 15 * 1024 * 1024; // 15 MB
  static const int maxDataRows = 5000;

  static ParsedSpreadsheet parse(String fileName, Uint8List bytes) {
    final cleanName = fileName.trim().isEmpty ? 'import.xlsx' : fileName.trim();
    if (bytes.isEmpty) {
      throw ArgumentError('الملف المختار فارغ ولا يحتوي على بيانات.');
    }
    if (bytes.length > maxFileSizeBytes) {
      throw ArgumentError('حجم الملف يتجاوز الحد الأقصى المسموح (5 ميجابايت).');
    }

    final lower = cleanName.toLowerCase();
    if (lower.endsWith('.xls')) {
      throw ArgumentError(
        'صيغة .xls القديمة غير مدعومة؛ يرجى حفظ الملف بصيغة .xlsx أو .csv.',
      );
    }

    final looksLikeZip =
        bytes.length >= 4 && bytes[0] == 0x50 && bytes[1] == 0x4B;
    final looksLikeLegacyOle = bytes.length >= 8 &&
        bytes[0] == 0xD0 &&
        bytes[1] == 0xCF &&
        bytes[2] == 0x11 &&
        bytes[3] == 0xE0;

    if (looksLikeLegacyOle) {
      throw ArgumentError(
        'الملف بصيغة .xls الثنائية القديمة؛ يرجى حفظه بصيغة Excel حديثة (.xlsx) أو CSV.',
      );
    }

    if (lower.endsWith('.xlsx') || looksLikeZip) {
      if (!looksLikeZip) {
        throw ArgumentError('ملف XLSX تالف أو غير صالح (توقيع ZIP مفقود).');
      }
      return _parseXlsx(cleanName, bytes);
    }

    if (lower.endsWith('.csv') || lower.endsWith('.tsv')) {
      return _parseCsv(cleanName, bytes);
    }

    throw ArgumentError('يرجى اختيار ملف بصيغة .xlsx أو .csv فقط.');
  }

  static ParsedSpreadsheet _parseXlsx(String fileName, Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final entries = <String, Uint8List>{};
    var totalUncompressed = 0;

    for (final file in archive.files) {
      if (!file.isFile) continue;
      final entryName = file.name.replaceFirst(RegExp(r'^/+'), '');
      final isRelevant = entryName == 'xl/sharedStrings.xml' ||
          entryName == 'xl/workbook.xml' ||
          entryName == 'xl/_rels/workbook.xml.rels' ||
          entryName.startsWith('xl/worksheets/');
      if (!isRelevant) continue;

      if (file.size > maxUncompressedXmlBytes - totalUncompressed) {
        throw ArgumentError(
          'محتوى ملف Excel مضغوط بشكل مفرط أو يتجاوز الحد المسموح.',
        );
      }
      final data = Uint8List.fromList(file.content as List<int>);
      totalUncompressed += data.length;
      if (totalUncompressed > maxUncompressedXmlBytes) {
        throw ArgumentError(
          'محتوى ملف Excel مضغوط بشكل مفرط أو يتجاوز الحد المسموح.',
        );
      }
      entries[entryName] = data;
    }

    final sharedStringsBytes = entries['xl/sharedStrings.xml'];
    final sharedStrings = sharedStringsBytes != null
        ? _parseSharedStrings(sharedStringsBytes)
        : const <String>[];

    final resolved = _resolveFirstWorksheet(entries);
    final sheetBytes = entries[resolved.path];
    if (sheetBytes == null) {
      throw ArgumentError('لم يتم العثور على ورقة بيانات صالحة داخل ملف Excel.');
    }

    final rawRows = _parseWorksheetRows(sheetBytes, sharedStrings);
    final nonEmptyRows = rawRows
        .where((row) => row.cells.any((c) => c.trim().isNotEmpty))
        .toList();
    if (nonEmptyRows.isEmpty) {
      throw ArgumentError('ورقة العمل الأولى في ملف Excel فارغة.');
    }

    final headers = nonEmptyRows.first.cells.map((c) => c.trim()).toList();
    if (headers.every((h) => h.isEmpty)) {
      throw ArgumentError('صف العناوين الأول في الملف فارغ.');
    }

    final dataRows = nonEmptyRows.skip(1).take(maxDataRows).map((row) {
      final padded = row.cells.length < headers.length
          ? [
              ...row.cells,
              ...List.filled(headers.length - row.cells.length, ''),
            ]
          : row.cells;
      return SpreadsheetRow(rowNumber: row.rowNumber, cells: padded);
    }).toList();

    return ParsedSpreadsheet(
      fileName: fileName,
      formatLabel: 'XLSX',
      sheetName: resolved.name,
      headers: headers,
      rows: dataRows,
    );
  }

  static ParsedSpreadsheet _parseCsv(String fileName, Uint8List bytes) {
    final text = _decodeUtf8WithBom(bytes);
    final nonEmpty =
        _splitCsvRecords(text).where((l) => l.trim().isNotEmpty).toList();
    if (nonEmpty.isEmpty) {
      throw ArgumentError('ملف CSV فارغ.');
    }
    final delimiter = _detectDelimiter(nonEmpty.first);
    final parsed = <SpreadsheetRow>[];
    for (var i = 0; i < nonEmpty.length; i++) {
      final cells =
          _parseCsvLine(nonEmpty[i], delimiter).map((c) => c.trim()).toList();
      if (cells.any((c) => c.isNotEmpty)) {
        parsed.add(SpreadsheetRow(rowNumber: i + 1, cells: cells));
      }
    }
    if (parsed.isEmpty) {
      throw ArgumentError('ملف CSV لا يحتوي على صفوف صالحة.');
    }
    final headers = parsed.first.cells;
    final dataRows = parsed.skip(1).take(maxDataRows).map((row) {
      final padded = row.cells.length < headers.length
          ? [
              ...row.cells,
              ...List.filled(headers.length - row.cells.length, ''),
            ]
          : row.cells;
      return SpreadsheetRow(rowNumber: row.rowNumber, cells: padded);
    }).toList();

    return ParsedSpreadsheet(
      fileName: fileName,
      formatLabel: 'CSV',
      sheetName: 'CSV',
      headers: headers,
      rows: dataRows,
    );
  }

  /// Parses XML safely while rejecting DTD/DOCTYPE/ENTITY declarations (XXE guard).
  static XmlDocument _parseSecureXml(Uint8List xmlBytes) {
    final text = _decodeUtf8WithBom(xmlBytes);
    final upper = text.toUpperCase();
    if (upper.contains('<!DOCTYPE') || upper.contains('<!ENTITY')) {
      throw ArgumentError(
        'تم رفض ملف XML لاحتوائه على تعريفات خارجية غير آمنة (DOCTYPE/ENTITY).',
      );
    }
    return XmlDocument.parse(text);
  }

  static List<String> _parseSharedStrings(Uint8List xmlBytes) {
    final doc = _parseSecureXml(xmlBytes);
    return doc.findAllElements('si').map(_extractAllText).toList();
  }

  static ({String name, String path}) _resolveFirstWorksheet(
    Map<String, Uint8List> entries,
  ) {
    var sheetName = 'Sheet1';
    var targetRelId = '';
    final wbBytes = entries['xl/workbook.xml'];
    if (wbBytes != null) {
      final doc = _parseSecureXml(wbBytes);
      final sheets = doc.findAllElements('sheet');
      if (sheets.isNotEmpty) {
        final first = sheets.first;
        final nameAttr = first.getAttribute('name');
        if (nameAttr != null && nameAttr.trim().isNotEmpty) {
          sheetName = nameAttr;
        }
        targetRelId = first.getAttribute('r:id') ??
            first.getAttribute(
              'id',
              namespaceUri:
                  'http://schemas.openxmlformats.org/officeDocument/2006/relationships',
            ) ??
            '';
      }
    }

    final relBytes = entries['xl/_rels/workbook.xml.rels'];
    if (targetRelId.isNotEmpty && relBytes != null) {
      final relDoc = _parseSecureXml(relBytes);
      for (final el in relDoc.findAllElements('Relationship')) {
        if (el.getAttribute('Id') == targetRelId) {
          final target =
              (el.getAttribute('Target') ?? '').replaceFirst(RegExp(r'^/+'), '');
          final normalized = target.startsWith('xl/') ? target : 'xl/$target';
          if (entries.containsKey(normalized)) {
            return (name: sheetName, path: normalized);
          }
        }
      }
    }

    if (entries.containsKey('xl/worksheets/sheet1.xml')) {
      return (name: sheetName, path: 'xl/worksheets/sheet1.xml');
    }
    final candidates = entries.keys
        .where((k) => k.startsWith('xl/worksheets/'))
        .toList()
      ..sort();
    return (
      name: sheetName,
      path: candidates.isNotEmpty
          ? candidates.first
          : 'xl/worksheets/sheet1.xml',
    );
  }

  static List<SpreadsheetRow> _parseWorksheetRows(
    Uint8List xmlBytes,
    List<String> sharedStrings,
  ) {
    final doc = _parseSecureXml(xmlBytes);
    final parsedRows = <SpreadsheetRow>[];

    for (final rowEl in doc.findAllElements('row')) {
      if (parsedRows.length > maxDataRows + 1) break;
      final explicitRowNum =
          int.tryParse(rowEl.getAttribute('r') ?? '') ?? (parsedRows.length + 1);
      final rowCells = <int, String>{};
      var maxCol = -1;
      var sequentialCol = 0;

      for (final child in rowEl.childElements) {
        if (child.name.local != 'c') continue;
        final cellRef = child.getAttribute('r') ?? '';
        final colIndex =
            cellRef.isNotEmpty ? _columnIndexFromRef(cellRef) : sequentialCol;
        sequentialCol = colIndex + 1;
        if (colIndex > maxCol) maxCol = colIndex;
        rowCells[colIndex] = _extractCellValue(child, sharedStrings).trim();
      }

      if (maxCol >= 0) {
        final list = List<String>.generate(
          maxCol + 1,
          (col) => rowCells[col] ?? '',
        );
        parsedRows.add(SpreadsheetRow(rowNumber: explicitRowNum, cells: list));
      }
    }
    return parsedRows;
  }

  static String _extractCellValue(XmlElement cellEl, List<String> sharedStrings) {
    final type = cellEl.getAttribute('t') ?? '';
    var vText = '';
    var inlineText = '';

    for (final child in cellEl.childElements) {
      switch (child.name.local) {
        case 'v':
          vText = child.innerText;
        case 'is':
          inlineText = _extractAllText(child);
      }
    }

    switch (type) {
      case 's':
        final idx = int.tryParse(vText.trim());
        if (idx == null || idx < 0 || idx >= sharedStrings.length) return '';
        return sharedStrings[idx];
      case 'inlineStr':
        return inlineText;
      case 'str':
      case 'e':
        return vText;
      case 'b':
        return vText.trim() == '1' ? 'true' : 'false';
      default:
        return _formatNumericCell(vText);
    }
  }

  static String _formatNumericCell(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final asDouble = double.tryParse(trimmed);
    if (asDouble == null) return trimmed;
    if (asDouble % 1.0 == 0.0 && asDouble >= -9.0e14 && asDouble <= 9.0e14) {
      return asDouble.toInt().toString();
    }
    if (asDouble > 0.0 && asDouble < 1.0) {
      final totalMinutes = (asDouble * 24.0 * 60.0).round().clamp(0, 1439);
      final hh = (totalMinutes ~/ 60).toString().padLeft(2, '0');
      final mm = (totalMinutes % 60).toString().padLeft(2, '0');
      return '$hh:$mm';
    }
    return trimmed;
  }

  static String _extractAllText(XmlNode node) {
    final sb = StringBuffer();
    void walk(XmlNode n) {
      if (n is XmlElement && n.name.local == 't') {
        sb.write(n.innerText);
        return;
      }
      for (final child in n.children) {
        walk(child);
      }
    }

    walk(node);
    return sb.toString();
  }

  static int _columnIndexFromRef(String ref) {
    var result = 0;
    for (final code in ref.codeUnits) {
      final isUpper = code >= 0x41 && code <= 0x5A;
      final isLower = code >= 0x61 && code <= 0x7A;
      if (!isUpper && !isLower) break;
      final upper = isLower ? code - 0x20 : code;
      result = result * 26 + (upper - 0x41 + 1);
    }
    return (result - 1) < 0 ? 0 : result - 1;
  }

  static String _decodeUtf8WithBom(Uint8List bytes) {
    final hasBom = bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF;
    final slice = hasBom ? bytes.sublist(3) : bytes;
    return utf8.decode(slice, allowMalformed: true);
  }

  static List<String> _splitCsvRecords(String text) {
    final records = <String>[];
    final current = StringBuffer();
    var inQuotes = false;
    var i = 0;
    while (i < text.length) {
      final ch = text[i];
      if (ch == '"') {
        inQuotes = !inQuotes;
        current.write(ch);
      } else if ((ch == '\n' || ch == '\r') && !inQuotes) {
        if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
        records.add(current.toString());
        current.clear();
      } else {
        current.write(ch);
      }
      i++;
    }
    if (current.isNotEmpty) records.add(current.toString());
    return records;
  }

  static String _detectDelimiter(String headerLine) {
    final commas = ','.allMatches(headerLine).length;
    final semis = ';'.allMatches(headerLine).length;
    final tabs = '\t'.allMatches(headerLine).length;
    if (tabs >= commas && tabs >= semis && tabs > 0) return '\t';
    if (semis > commas) return ';';
    return ',';
  }

  static List<String> _parseCsvLine(String line, String delimiter) {
    final out = <String>[];
    final cur = StringBuffer();
    var inQuotes = false;
    var i = 0;
    while (i < line.length) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          cur.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == delimiter && !inQuotes) {
        out.add(cur.toString());
        cur.clear();
      } else {
        cur.write(ch);
      }
      i++;
    }
    out.add(cur.toString());
    return out;
  }
}
