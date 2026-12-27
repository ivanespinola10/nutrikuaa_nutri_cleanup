import 'dart:html' as html;
import 'dart:typed_data';

Future<bool> saveFoodCsv(Uint8List data) async {
  final url = html.Url.createObjectUrlFromBlob(html.Blob([data],'text/csv;charset=utf-8'));
  final anchor = html.AnchorElement(href:url)..download='Nutrikuaa-alimentos-100g.csv';
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  Future<void>.delayed(const Duration(seconds:30),()=>html.Url.revokeObjectUrl(url));
  return true;
}
