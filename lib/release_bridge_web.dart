import 'dart:js_interop';

@JS('releaseGuard.verify')
external String _verify(String app, String build);
@JS('releaseGuard.apply')
external JSPromise<JSString> _apply(String app, String build, JSFunction ready);

String verifyRelease(String build) {
  try {
    return _verify('DailyWords', build);
  } catch (_) {
    return '';
  }
}

Future<String> applyRelease(String build, bool Function() ready) async {
  try {
    return (await _apply('DailyWords', build, ready.toJS).toDart).toDart;
  } catch (_) {
    return 'blocked';
  }
}
