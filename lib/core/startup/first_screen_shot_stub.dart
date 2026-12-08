import 'dart:typed_data';

// Not a web build: no start-up picture.
String? firstScreenMeta() => null;
void saveFirstScreen(Uint8List rgba, int width, int height, String meta) {}
void dropFirstScreen() {}
void firstScreenReady() {}
int? firstScreenShownAt() => null;
