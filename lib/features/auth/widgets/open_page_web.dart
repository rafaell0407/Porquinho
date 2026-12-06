import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Abre uma página do próprio site (ex.: `/politica-de-privacidade.html`)
/// em nova aba.
void openSitePage(String path) {
  final window = globalContext['window']! as JSObject;
  window.callMethod<JSAny?>(
    'open'.toJS,
    path.toJS,
    '_blank'.toJS,
    'noopener'.toJS,
  );
}
