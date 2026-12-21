import 'package:web/web.dart' as web;

// Recreate the page and its worker without retaining any unlocked routes.
void restartLockedSession() => web.window.location.reload();
