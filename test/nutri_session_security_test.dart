import 'package:flutter_test/flutter_test.dart';
import 'package:nutrikuaa_app/nutri/application/backup_reminder.dart';
import 'package:nutrikuaa_app/nutri/application/commercial_access.dart';
import 'package:nutrikuaa_app/nutri/application/nutri_backup_service.dart';

void main() {
  test('reminder threshold and clock rollback', () {
    const week = Duration(days: 7);
    expect(BackupReminder.isDue(1, week.inMilliseconds), isFalse);
    expect(BackupReminder.isDue(0, week.inMilliseconds), isTrue);
    expect(BackupReminder.isDue(10, 1), isTrue);
  });
  test('restore counts only active patients, including legacy default', () {
    final rows = <Map<String,int>>[{}, {}, {}, {'is_active':0}];
    const free = CommercialAccess.free();
    NutriBackupService.checkPatients(rows, free);
    rows.add({'is_active':1});
    expect(() => NutriBackupService.checkPatients(rows, free), throwsA(isA<BackupPatientLimit>()));
    NutriBackupService.checkPatients(rows, const CommercialAccess.premium());
    expect(() => NutriBackupService.checkPatients([{'is_active':2}], free), throwsFormatException);
  });
}
