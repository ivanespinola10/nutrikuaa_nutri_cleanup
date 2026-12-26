// Web uses the browser's own PDF viewer rather than runtime PDF.js downloads.
// Keep the existing native preview for development builds.
export 'local_pdf_preview_native.dart'
    if (dart.library.js_interop) 'local_pdf_preview_web.dart';
