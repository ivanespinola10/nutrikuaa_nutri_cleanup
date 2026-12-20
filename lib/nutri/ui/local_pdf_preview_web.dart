import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import '../localization/nutri_i18n.dart';

/// Preview only PDF bytes produced locally. A blob URL does not upload the
/// document, involve a PDF.js CDN, or write a plaintext copy to app storage.
class LocalPdfPreview extends StatefulWidget {
  const LocalPdfPreview({
    super.key,
    required this.bytes,
    required this.fileName,
  });

  final Uint8List bytes;
  final String fileName;

  @override
  State<LocalPdfPreview> createState() => _LocalPdfPreviewState();
}

class _LocalPdfPreviewState extends State<LocalPdfPreview> {
  late String _url;

  String get _title => switch (NutriI18n.languageCode) {
    'en' => 'PDF preview',
    'pt' => 'Visualização do PDF',
    _ => 'Vista previa del PDF',
  };

  String get _downloadLabel => switch (NutriI18n.languageCode) {
    'en' => 'Download PDF',
    'pt' => 'Baixar PDF',
    _ => 'Descargar PDF',
  };

  String get _downloadNotice => switch (NutriI18n.languageCode) {
    'en' => 'The downloaded PDF is not encrypted. Store it securely.',
    'pt' => 'O PDF baixado não é criptografado. Guarde-o com segurança.',
    _ => 'El PDF descargado no está cifrado. Guárdalo de forma segura.',
  };

  String get _fallbackNotice => switch (NutriI18n.languageCode) {
    'en' => 'Inline PDF viewing is disabled in this browser. Use the download button.',
    'pt' => 'A visualização integrada está desativada no navegador. Use o botão de download.',
    _ => 'La vista previa integrada está desactivada en este navegador. Usa el botón de descarga.',
  };

  bool get _canPreview => web.window.navigator.pdfViewerEnabled;

  String _createUrl() => web.URL.createObjectURL(
    web.Blob(
      <JSAny>[widget.bytes.toJS].toJS,
      web.BlobPropertyBag(type: 'application/pdf'),
    ),
  );

  @override
  void initState() {
    super.initState();
    _url = _createUrl();
  }

  @override
  void didUpdateWidget(covariant LocalPdfPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.bytes, widget.bytes)) {
      final oldUrl = _url;
      _url = _createUrl();
      web.URL.revokeObjectURL(oldUrl);
    }
  }

  @override
  void dispose() {
    web.URL.revokeObjectURL(_url);
    super.dispose();
  }

  void _download() {
    final anchor = web.HTMLAnchorElement()
      ..href = _url
      ..download = widget.fileName
      ..style.display = 'none';
    web.document.body?.appendChild(anchor);
    try {
      anchor.click();
    } finally {
      anchor.remove();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              FilledButton.icon(
                onPressed: _download,
                icon: const Icon(Icons.download_outlined),
                label: Text(_downloadLabel),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(_downloadNotice)),
            ],
          ),
        ),
        if (_canPreview)
          SizedBox(
            height: 700,
            child: HtmlElementView.fromTagName(
              key: ValueKey(_url),
              tagName: 'iframe',
              onElementCreated: (element) {
                final frame = element as web.HTMLIFrameElement;
                frame
                  ..title = _title
                  ..src = _url
                  ..referrerPolicy = 'no-referrer'
                  ..style.border = '0'
                  ..style.width = '100%'
                  ..style.height = '100%';
              },
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: Text(_fallbackNotice),
          ),
      ],
    );
  }
}
