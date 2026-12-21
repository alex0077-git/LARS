import 'package:flutter/material.dart';

/// Short or narrow windows use the tighter layout so the page still fits.
/// A wide Windows window keeps the desktop layout even when the frame leaves
/// the client a little under 700 logical pixels tall.
bool larsIsCompact(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  if (size.width >= 1200 && size.height >= 640) return false;
  return size.height < 700 || size.width < 1000;
}

/// A short landscape phone needs a denser ground page than a taller phone.
bool larsIsShort(BuildContext context) {
  return MediaQuery.sizeOf(context).height < 380;
}

/// Phone-height windows fill the screen. Taller windows keep cards around the readings.
bool larsFillsPhoneHeight(BuildContext context) {
  return MediaQuery.sizeOf(context).height < 520;
}

/// True when the phone is being held upright.
bool larsIsPortrait(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.height > size.width;
}
