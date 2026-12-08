import 'package:flutter/material.dart';

/// Gut lesbare Schriftfarbe auf der Akzentfarbe.
///
/// Der Akzent der App ist ein helles Beige; weiße Schrift darauf wäre kaum zu
/// lesen.
Color tuningOnAccent(ColorScheme scheme) =>
    ThemeData.estimateBrightnessForColor(scheme.primary) == Brightness.light
    ? Colors.black
    : Colors.white;
