import 'package:flutter/material.dart';
import 'city_fonts.dart';

const cityViolet = Color(0xff6336d8);
const cityAmber = Color(0xffffb86b);
const cityInk = Color(0xff181523);

ThemeData cityTheme(bool dark, {Color? accent}) {
  final custom = accent != null;
  final seeded = ColorScheme.fromSeed(seedColor: accent ?? cityViolet, brightness: dark ? Brightness.dark : Brightness.light);
  final primary = custom ? seeded.primary : (dark ? const Color(0xffa78bfa) : cityViolet);
  final ground = custom ? Color.alphaBlend((accent ?? cityViolet).withValues(alpha:dark ? .16:.09),dark?const Color(0xff101419):Colors.white) : (dark ? const Color(0xff12101c) : const Color(0xfff7f5fc));
  final surface = custom ? Color.alphaBlend((accent ?? cityViolet).withValues(alpha:dark ? .14:.045),dark?const Color(0xff22262b):Colors.white) : (dark ? const Color(0xff191626) : Colors.white);
  final text = custom ? seeded.onSurface : (dark ? const Color(0xffece8f6) : cityInk);
  final muted = custom ? seeded.onSurfaceVariant : (dark ? const Color(0xffc7c0da) : const Color(0xff494359));
  final line = custom ? Color.alphaBlend(primary.withValues(alpha:.20),surface) : (dark ? const Color(0xff423c59) : const Color(0xffccc4df));
  final scheme = (custom ? seeded : ColorScheme.fromSeed(seedColor: primary, brightness: dark ? Brightness.dark : Brightness.light)).copyWith(
    primary: primary, onPrimary: custom ? seeded.onPrimary : (dark ? const Color(0xff230c59) : Colors.white),
    surface: surface, onSurface: text, onSurfaceVariant: muted, outlineVariant: line,
    secondary:custom?seeded.secondary:(dark?const Color(0xffc4b5fd):const Color(0xff7549e8)),
    tertiary:dark?const Color(0xffe8bc68):const Color(0xff856213),
    onTertiary:dark?const Color(0xff3b2800):Colors.white,
    tertiaryContainer:dark?const Color(0xff856213):const Color(0xffe8bc68),
    onTertiaryContainer:dark?const Color(0xffffe8b8):const Color(0xff3b2800),
    surfaceContainer:custom?Color.alphaBlend(primary.withValues(alpha:.09),surface):(dark?const Color(0xff1e1b2e):const Color(0xffece7f8)),
    surfaceContainerHigh:custom?Color.alphaBlend(primary.withValues(alpha:.14),surface):(dark?const Color(0xff28243b):const Color(0xffe5dff3)),
    primaryContainer: custom ? seeded.primaryContainer : (dark ? const Color(0xff4c28a8) : const Color(0xffede9fe)),
    onPrimaryContainer: custom ? seeded.onPrimaryContainer : (dark ? const Color(0xffede9fe) : const Color(0xff3b1d8c)),
    surfaceContainerLow: custom ? Color.alphaBlend(primary.withValues(alpha:.06), ground) : (dark ? const Color(0xff191626) : const Color(0xfff3effb)),
  );
  return ThemeData(useMaterial3: true, colorScheme: scheme, scaffoldBackgroundColor: ground,
    pageTransitionsTheme:const PageTransitionsTheme(builders:{TargetPlatform.android:FadeUpwardsPageTransitionsBuilder(),TargetPlatform.windows:FadeUpwardsPageTransitionsBuilder(),TargetPlatform.linux:FadeUpwardsPageTransitionsBuilder()}),
    dividerColor: line, appBarTheme: AppBarTheme(backgroundColor: ground, foregroundColor: text, elevation: 0, scrolledUnderElevation: 0, centerTitle: true),
    dialogTheme: DialogThemeData(backgroundColor: surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26))),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: primary, linearTrackColor: scheme.primaryContainer),
    materialTapTargetSize: MaterialTapTargetSize.padded,
    navigationBarTheme: NavigationBarThemeData(height: 76, elevation: 0, backgroundColor: surface, indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)), indicatorColor: scheme.primaryContainer, labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
    snackBarTheme: SnackBarThemeData(behavior:SnackBarBehavior.floating,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18))),
    cardTheme:CardThemeData(color:surface,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(20),side:BorderSide(color:line))),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: surface, showDragHandle: true, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28)))),
    textTheme: CityFonts.bodyTheme(TextTheme(bodyMedium: TextStyle(fontSize: 14, color: text, height: 1.42), bodySmall: TextStyle(fontSize: 12, color: muted, height: 1.35), titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: text), headlineSmall: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: text, letterSpacing: -.45))),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(0,48), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), textStyle: const TextStyle(fontSize: 14,fontWeight: FontWeight.w700), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(0,44), side: BorderSide(color: line), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)))),
    inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: surface, isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: line)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: line)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: primary, width: 1.7))),
    chipTheme: ChipThemeData(backgroundColor: surface, selectedColor: primary, side: BorderSide(color: line), shape: const StadiumBorder(), showCheckmark: false, labelStyle: TextStyle(fontSize: 12,color: text,fontWeight: FontWeight.w700), secondaryLabelStyle: TextStyle(color: scheme.onPrimary,fontSize: 12,fontWeight: FontWeight.w700), padding: const EdgeInsets.symmetric(horizontal: 5,vertical: 1)),
  );
}
