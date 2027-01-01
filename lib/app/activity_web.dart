import 'dart:js_interop';
@JS('pmComplete')
external void _complete();
void reportAttempt() {
  try { _complete(); } catch (_) { /* Optional web statistics. */ }
}
