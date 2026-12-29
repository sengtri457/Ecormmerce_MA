import 'dart:typed_data';
import 'image_saver_device.dart'
    if (dart.library.js_interop) 'image_saver_web.dart'
    as platform;

/// Saves a PNG to the phone's photos, or downloads it in a browser.
/// False when the shopper did not allow it or it could not be saved.
Future<bool> savePng(Uint8List bytes, {required String name}) =>
    platform.savePng(bytes, name);
