import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';

Future<bool> saveFoodCsv(Uint8List data) async {
  final location = await getSaveLocation(suggestedName:'Nutrikuaa-alimentos-100g.csv');
  if (location == null) return false;
  await XFile.fromData(data,mimeType:'text/csv').saveTo(location.path);
  return true;
}
