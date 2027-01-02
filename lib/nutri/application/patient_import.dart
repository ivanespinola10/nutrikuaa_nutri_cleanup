import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';

import '../domain/patient.dart';

class ImportProblem implements Exception {
  final String message;
  const ImportProblem(this.message);
}

class PatientPreview {
  final Map<int, Patient> ready = {};
  final Map<int, String> skipped = {};
  final List<String> ignored = [];
}

class PatientImport {
  static const maxBytes = 2 * 1024 * 1024;
  static const _headers = {
    'nombre': 'first', 'nombres': 'first', 'firstname': 'first',
    'nome': 'first', 'name': 'first', 'nombrecompleto': 'first',
    'apellido': 'last', 'apellidos': 'last', 'lastname': 'last', 'sobrenome': 'last',
    'correo': 'email', 'correoelectronico': 'email', 'email': 'email',
    'telefono': 'phone', 'celular': 'phone', 'phone': 'phone', 'telefone': 'phone',
    'fechadenacimiento': 'birth', 'fechanacimiento': 'birth', 'nacimiento': 'birth',
    'datadenascimento': 'birth', 'dateofbirth': 'birth', 'birthdate': 'birth',
  };

  static String _key(String s) => s.toLowerCase().replaceAll(RegExp(r'[\s_.-]'), '')
      .replaceAll('á','a').replaceAll('é','e').replaceAll('í','i')
      .replaceAll('ó','o').replaceAll('ú','u');

  static List<List<String>> _read(String name, Uint8List bytes) {
    if (name.toLowerCase().endsWith('.csv')) {
      final raw = utf8.decode(bytes).replaceAll('\r\n','\n').replaceAll('\r','\n').trim();
      final header = raw.split('\n').first;
      final sep = [';', ',', '\t'].reduce((a,b) =>
          header.split(a).length >= header.split(b).length ? a : b);
      return CsvToListConverter(fieldDelimiter: sep, eol: '\n',
          shouldParseNumbers: false, allowInvalid: false)
          .convert(raw).map((r) => r.map((v) => v?.toString().trim() ?? '').toList()).toList();
    }
    if (!name.toLowerCase().endsWith('.xlsx')) {
      throw const ImportProblem('Guardá el archivo como Excel (.xlsx) o CSV UTF-8.');
    }
    // Bound the declared expanded size before decoding the workbook.
    final data = ByteData.sublistView(bytes);
    var expanded = 0;
    for (var i = 0; i + 46 <= bytes.length; i++) {
      if (bytes[i] == 80 && data.getUint32(i, Endian.little) == 0x02014b50) {
        expanded += data.getUint32(i + 24, Endian.little);
      }
    }
    if (expanded == 0 || expanded > 12 * 1024 * 1024) {
      throw const ImportProblem('Usá un Excel más pequeño o guardá la hoja como CSV UTF-8.');
    }
    final sheet = Excel.decodeBytes(bytes).tables.values.first;
    if (sheet.maxRows > 501 || sheet.maxColumns > 64) {
      throw const ImportProblem('Usá hasta 500 pacientes y 64 columnas en la primera hoja.');
    }
    return sheet.rows.map((row) => row.map((cell) {
      final v = cell?.value;
      if (v is FormulaCellValue) {
        throw const ImportProblem('Hay fórmulas. Pegá solo valores y volvé a intentar.');
      }
      if (v is DateCellValue) return '${v.year}-${v.month}-${v.day}';
      if (v is DateTimeCellValue) return '${v.year}-${v.month}-${v.day}';
      return v?.toString().trim() ?? '';
    }).toList()).toList();
  }

  static DateTime? _date(String value) {
    final parts = value.split(RegExp(r'[-/]'));
    if (parts.length != 3) return null;
    final iso = parts.first.length == 4;
    final year = parts[iso ? 0 : 2];
    if (year.length != 4) return null;
    final y = int.tryParse(year), m = int.tryParse(parts[1]), d = int.tryParse(parts[iso ? 2 : 0]);
    if (y == null || m == null || d == null || y < 1900) return null;
    final date = DateTime(y,m,d);
    return date.year == y && date.month == m && date.day == d &&
        !date.isAfter(DateTime.now()) ? date : null;
  }

  static PatientPreview preview(String name, Uint8List bytes, Iterable<Patient> existing) {
    if (bytes.length > maxBytes) throw const ImportProblem('El máximo es 2 MB.');
    late final List<List<String>> rows;
    try {
      rows = _read(name, bytes);
    } on ImportProblem {
      rethrow;
    } catch (_) {
      throw const ImportProblem('No pudimos leer el archivo. Probá con un CSV UTF-8 o Excel sin contraseña.');
    }
    if (rows.length < 2 || rows.length > 501 || rows.first.length > 64) {
      throw const ImportProblem('Incluí encabezados y entre 1 y 500 pacientes, con hasta 64 columnas.');
    }
    final result = PatientPreview();
    final positions = <String,int>{};
    for (var i=0; i<rows.first.length; i++) {
      final label = rows.first[i];
      final field = _headers[_key(label)];
      if (field == null) {
        if (label.isNotEmpty) result.ignored.add(label);
      } else if (positions.containsKey(field)) {
        throw const ImportProblem('Hay columnas repetidas. Dejá una sola por campo.');
      } else {
        positions[field] = i;
      }
    }
    if (!positions.containsKey('first')) throw const ImportProblem('Falta la columna Nombre.');
    final seen = <String>{};
    String identity(Patient p) => _key(p.displayName);
    for (final p in existing) {
      seen.add(identity(p));
    }
    for (var i=1; i<rows.length; i++) {
      final row = rows[i];
      if (row.every((s)=>s.isEmpty)) continue;
      String? value(String field) {
        final j = positions[field];
        return j == null || j >= row.length || row[j].isEmpty ? null : row[j];
      }
      final first = value('first'), last = value('last') ?? '', email = value('email');
      final birth = value('birth'), phone = value('phone');
      final date = birth == null ? null : _date(birth);
      if (row.length > rows.first.length) {
        result.skipped[i+1] = 'Sobran columnas';
      } else if (first == null || _key(first).isEmpty) {
        result.skipped[i+1] = 'Falta el nombre';
      } else if (first.length > 120 || last.length > 120 || (phone?.length ?? 0)>40 ||
          (email?.length ?? 0)>254) {
        result.skipped[i+1] = 'Campo demasiado largo';
      } else if (birth != null && date == null) {
        result.skipped[i+1] = 'Revisá la fecha de nacimiento';
      } else if (email != null && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
        result.skipped[i+1] = 'Revisá el correo';
      } else {
        final patient = Patient(firstName:first, lastName:last, dateOfBirth:date, email:email, phone:phone);
        if (!seen.add(identity(patient))) {
          result.skipped[i+1] = 'Posible duplicado por nombre y apellido';
        } else {
          result.ready[i+1] = patient;
        }
      }
    }
    return result;
  }
}
