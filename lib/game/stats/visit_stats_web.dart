import 'dart:js_interop';

@JS('visits')
external _Visits? get _visits;

extension type _Visits(JSObject _) implements JSObject {
  external void event(String name);
}

/// Adds one to today's count for [name] (lowercase, digits and dashes).
/// Silent when the counter is not loaded or switched off by the browser.
void countVisitEvent(String name) {
  try {
    _visits?.event(name);
  } on Object {
    // Counting never gets in the player's way.
  }
}
