import 'package:flutter/services.dart';

/// Canal compartido para la comunicación con la plataforma Android.
class NativeChannel {
  NativeChannel._();

  static const String name = 'com.example.zylix/channel';
  static const MethodChannel channel = MethodChannel(name);
}
