import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrikuaa_app/nutri/application/patient_import.dart';
import 'package:nutrikuaa_app/nutri/data/nutri_database.dart';
import 'package:nutrikuaa_app/nutri/data/patient_repository.dart';
import 'package:nutrikuaa_app/nutri/domain/patient.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  PatientPreview csv(String data, [List<Patient> existing = const []]) =>
      PatientImport.preview('pacientes.csv', utf8.encode(data), existing);

  test('CSV preserves phones, accents and dates and excludes invalid rows', () {
    final p = csv('\uFEFFNombre;Apellido;Teléfono;Fecha de nacimiento;Correo;Otro\r\n'
        'Ana;Pérez;0091;29/02/2000;a@b.com;x\r\n'
        'Ana;Perez;0091;29/02/2000;;\r\n'
        'Mar;Luna;;31/02/2000;;\r\n'
        'Luis;Sol;;;;\r\n'
        'Sol;Mar;;;bad;\r\n',
        [Patient(firstName:'Luis', lastName:'Sol', isActive:false)]);
    expect(p.ready.keys, [2]);
    expect(p.ready[2]!.phone, '0091');
    expect(p.ready[2]!.dateOfBirth, DateTime(2000,2,29));
    expect(p.skipped.keys, [3,4,5,6]);
    expect(p.ignored, ['Otro']);
    expect(csv('Nombre,Apellido\nAna,"Pérez, López"').ready[2]!.lastName, 'Pérez, López');
  });

  test('rejects malformed and ambiguous input', () {
    for (final s in ['Correo\nx', 'Nombre,Nombre\nAna,Ana','Nombre']) {
      expect(()=>csv(s), throwsA(isA<ImportProblem>()));
    }
    expect(()=>PatientImport.preview('bad.xlsx',Uint8List(3),[]), throwsA(isA<ImportProblem>()));
  });

  test('real Excel workbook round trip', () {
    final book = Excel.createExcel();
    final sheet = book.tables.values.first;
    sheet.appendRow([TextCellValue('Nombre'), TextCellValue('Apellido'), TextCellValue('Teléfono')]);
    sheet.appendRow([TextCellValue('María'), TextCellValue('Peña'), TextCellValue('0012')]);
    final p = PatientImport.preview('TEST.XLSX', Uint8List.fromList(book.encode()!), []);
    expect(p.ready[2]!.displayName, 'María Peña');
    expect(p.ready[2]!.phone, '0012');
  });

  test('SQLite enforces limit, rollback, stale preview and successful import', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final db = NutriDatabase.forTesting(inMemoryDatabasePath);
    addTearDown(db.close);
    final repo = PatientRepository(database:db);
    final list = csv('Nombre\nAna\nBea\nCarla\nDiana').ready.values.toList();
    await expectLater(repo.importPatients([], list, activeLimit:3), throwsStateError);
    expect(await repo.importSnapshot(), isEmpty);
    final sql = await db.database;
    await sql.execute("CREATE TRIGGER fail_test BEFORE INSERT ON patients WHEN NEW.first_name='Bea' BEGIN SELECT RAISE(ABORT, 'test'); END");
    await expectLater(repo.importPatients([], list, activeLimit:null), throwsA(anything));
    expect(await repo.importSnapshot(), isEmpty);
    await sql.execute('DROP TRIGGER fail_test');
    await repo.importPatients([], list, activeLimit:null);
    await expectLater(repo.importPatients([], list, activeLimit:null), throwsStateError);
    expect((await repo.importSnapshot()).map((p)=>p.firstName), ['Ana','Bea','Carla','Diana']);
    final extra = List.generate(97, (i) => Patient(firstName:'Ficha $i', lastName:'QA'));
    await repo.importPatients(await repo.importSnapshot(), extra, activeLimit:null);
    final patients = await repo.search('');
    expect(patients.length, 101);
    expect(patients.any((p)=>p.firstName=='Ficha 96'), isTrue);
  });
}
