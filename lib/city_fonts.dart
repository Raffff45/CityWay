import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// The three typefaces specified by the Stitch editorial design. Start with system fonts,
/// then upgrade only after the actual font files have arrived. A missing
/// Internet connection must never prevent the guide from opening.
class CityFonts {
  static bool ready = false;
  static Future<bool>? _loading;
  static Future<bool> load() => _loading ??= _load();
  static Future<bool> _load() async {
    try {
      final requested = <TextStyle>[
        for(final weight in [FontWeight.w400,FontWeight.w500,FontWeight.w600,FontWeight.w700])
          GoogleFonts.manrope(fontWeight:weight),
        for(final weight in [FontWeight.w600,FontWeight.w700,FontWeight.w800])
          GoogleFonts.playfairDisplay(fontWeight:weight),
        GoogleFonts.splineSansMono(fontWeight:FontWeight.w600),
      ];
      await GoogleFonts.pendingFonts(requested).timeout(const Duration(seconds:20));
      ready=true;
    } catch (_) { ready=false; }
    return ready;
  }
  static TextTheme bodyTheme(TextTheme base) => ready ? GoogleFonts.manropeTextTheme(base) : base;
  static TextStyle headline({required double fontSize,FontWeight fontWeight=FontWeight.w700,double? letterSpacing,double? height}) {
    final base=TextStyle(fontSize:fontSize,fontWeight:fontWeight,letterSpacing:letterSpacing,height:height);
    return ready?GoogleFonts.manrope(textStyle:base):base;
  }
  /// Editorial hero headings only; keep controls and dense UI in Manrope.
  static TextStyle editorial({required double fontSize,FontWeight fontWeight=FontWeight.w700,Color? color,double? height,double? letterSpacing}){
    final base=TextStyle(fontSize:fontSize,fontWeight:fontWeight,color:color,height:height,letterSpacing:letterSpacing);
    return ready?GoogleFonts.playfairDisplay(textStyle:base):base.copyWith(fontFamilyFallback:const ['Georgia','Noto Serif','serif']);
  }
  static TextStyle mono({required double fontSize,FontWeight fontWeight=FontWeight.w600,Color? color}) {
    final base=TextStyle(fontSize:fontSize,fontWeight:fontWeight,color:color);
    return ready?GoogleFonts.splineSansMono(textStyle:base):base.copyWith(fontFamilyFallback:const ['Consolas','monospace']);
  }
}
