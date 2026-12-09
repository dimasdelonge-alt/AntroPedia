import 'dart:typed_data';

/// Stub untuk non-web (tes VM / desktop): tidak melakukan unduhan browser.
Future<bool> downloadBytesFile(
  Uint8List bytes,
  String filename, {
  String mimeType =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
}) async {
  return false;
}
