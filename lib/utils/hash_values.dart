/// Workaround for amap_flutter packages that use deprecated hashValues
/// This function was removed from Flutter SDK 3.27+
/// Reference: https://api.flutter.dev/flutter/foundation/hashValues.html

/// Combines up to twenty values into a single hash code.
///
/// This is a reimplementation of the deprecated [hashValues] function
/// that was removed from Flutter SDK 3.27+.
int hashValues(
  Object? arg01,
  Object? arg02, [
  Object? arg03 = _hashEnd,
  Object? arg04 = _hashEnd,
  Object? arg05 = _hashEnd,
  Object? arg06 = _hashEnd,
  Object? arg07 = _hashEnd,
  Object? arg08 = _hashEnd,
  Object? arg09 = _hashEnd,
  Object? arg10 = _hashEnd,
  Object? arg11 = _hashEnd,
  Object? arg12 = _hashEnd,
  Object? arg13 = _hashEnd,
  Object? arg14 = _hashEnd,
  Object? arg15 = _hashEnd,
  Object? arg16 = _hashEnd,
  Object? arg17 = _hashEnd,
  Object? arg18 = _hashEnd,
  Object? arg19 = _hashEnd,
  Object? arg20 = _hashEnd,
]) {
  int result = 0;
  result = _combine(result, arg01);
  result = _combine(result, arg02);
  result = _combine(result, arg03);
  result = _combine(result, arg04);
  result = _combine(result, arg05);
  result = _combine(result, arg06);
  result = _combine(result, arg07);
  result = _combine(result, arg08);
  result = _combine(result, arg09);
  result = _combine(result, arg10);
  result = _combine(result, arg11);
  result = _combine(result, arg12);
  result = _combine(result, arg13);
  result = _combine(result, arg14);
  result = _combine(result, arg15);
  result = _combine(result, arg16);
  result = _combine(result, arg17);
  result = _combine(result, arg18);
  result = _combine(result, arg19);
  result = _combine(result, arg20);
  return result;
}

const int _hashEnd = -0x61C88647;

int _combine(int hash, Object? object) {
  if (object == _hashEnd) {
    return hash;
  }
  int h = object.hashCode;
  return hash ^ (h + 0x9E3779B9 + (hash << 6) + (hash >> 2));
}