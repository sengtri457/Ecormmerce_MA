import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'image_saver_device.dart'
    if (dart.library.js_interop) 'image_saver_web.dart'
    as platform;

/// A picture of the [RepaintBoundary] with this key.
Future<Uint8List> capturePng(GlobalKey key) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 3);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}

/// Saves a PNG to the phone's photos, or downloads it in a browser.
/// False when the shopper did not allow it or it could not be saved.
Future<bool> savePng(Uint8List bytes, {required String name}) =>
    platform.savePng(bytes, name);
