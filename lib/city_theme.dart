import 'package:flutter/material.dart';
import 'city_fonts.dart';

const cityViolet = Color(0xff6759e8);
const cityAmber = Color(0xffffb86b);
const cityInk = Color(0xff1b2032);

ThemeData cityTheme(bool dark) {
  final primary = dark ? const Color(0xff8b80ff) : cityViolet;
  final ground = dark ? cityInk : const Color(0xfff5f6fa);
  final surface = dark ? const Color(0xff242a40) : Colors.white;
  final text = dark ? const Color(0xfff5f6fa) : cityInk;
  final muted = dark ? const Color(0xffa6aac2) : const Color(0xff595e72);
  final line = dark ? const Color(0xff2b3042) : const Color(0xffdde1fa);
  final scheme = ColorScheme.fromSeed(seedColor: primary, brightness: dark ? Brightness.dark : Brightness.light).copyWith(
    primary: primary, onPrimary: dark ? const Color(0xff150067) : Colors.white,
    surface: surface, onSurface: text, onSurfaceVariant: muted, outlineVariant: line,
    primaryContainer: dark ? const Color(0xff3d28be) : const Color(0xffe4dfff),
    onPrimaryContainer: dark ? const Color(0xffe4dfff) : const Color(0xff150067),
    surfaceContainerLow: dark ? const Color(0xff161b2d) : const Color(0xffeff0ff),
  );
  return ThemeData(useMaterial3: true, colorScheme: scheme, scaffoldBackgroundColor: ground,
    dividerColor: line, appBarTheme: AppBarTheme(backgroundColor: ground, foregroundColor: text, elevation: 0),
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    textTheme: CityFonts.bodyTheme(TextTheme(bodyMedium: TextStyle(fontSize: 14, color: text, height: 1.42), bodySmall: TextStyle(fontSize: 12, color: muted, height: 1.35), titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: text), headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: text, letterSpacing: -.25))),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(0,44), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), textStyle: const TextStyle(fontSize: 14,fontWeight: FontWeight.w700), shape: const StadiumBorder())),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(0,44), side: BorderSide(color: line), shape: const StadiumBorder())),
    inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: surface, isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide(color: line)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide(color: line))),
    chipTheme: ChipThemeData(backgroundColor: surface, selectedColor: primary, side: BorderSide(color: line), shape: const StadiumBorder(), showCheckmark: false, labelStyle: TextStyle(fontSize: 12,color: text,fontWeight: FontWeight.w700), secondaryLabelStyle: TextStyle(color: scheme.onPrimary,fontSize: 12,fontWeight: FontWeight.w700), padding: const EdgeInsets.symmetric(horizontal: 5,vertical: 1)),
  );
}
