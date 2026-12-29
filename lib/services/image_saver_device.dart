import 'package:flutter/services.dart';
import 'package:gal/gal.dart';

Future<bool> savePng(Uint8List bytes, String name) async {
  try {
    if (!await Gal.hasAccess() && !await Gal.requestAccess()) return false;
    await Gal.putImageBytes(bytes, name: name);
    return true;
  } on GalException {
    return false;
  } on PlatformException {
    return false;
  }
}
