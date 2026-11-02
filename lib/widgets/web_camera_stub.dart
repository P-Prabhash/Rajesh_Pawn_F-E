import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'app_notification.dart';

Future<Uint8List?> captureFromWebCamera(
  BuildContext context,
) async {
  AppNotification.info(
    context,
    'Browser camera is available only on Web.',
  );

  return null;
}