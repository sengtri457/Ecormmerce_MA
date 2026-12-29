import 'dart:convert';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

Future<bool> savePng(Uint8List bytes, String name) async {
  (web.document.createElement('a') as web.HTMLAnchorElement)
    ..href = 'data:image/png;base64,${base64Encode(bytes)}'
    ..download = '$name.png'
    ..click();
  return true;
}
