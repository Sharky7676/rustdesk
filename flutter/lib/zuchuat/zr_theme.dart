// Zuchuat IT & Cyber – charte graphique de ZuchuatRemote.
//
// Tout ce qui touche aux couleurs, aux polices et au thème est regroupé ici pour
// suivre facilement les mises à jour de RustDesk : common.dart n'est modifié que
// pour quelques constantes (MyTheme.accent…) et main.dart pour appeler zrTheme().
//
// Compatibilité : ce fichier compile avec Flutter 3.24.5 (Windows, macOS Intel) et
// Flutter 3.44 (macOS arm64). Il n'utilise donc ni DialogTheme / DialogThemeData,
// ni TabBarTheme / TabBarThemeData par leur nom : les thèmes de composants sont
// dérivés du thème d'origine avec copyWith().

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/widgets/tabbar_widget.dart';

const String kZrSerif = 'Source Serif 4';
const String kZrSans = 'IBM Plex Sans';
const String kZrMono = 'IBM Plex Mono';

const String kZrProductName = 'ZuchuatRemote';
const String kZrPublisher = 'Zuchuat IT & Cyber';
const String kZrWebsite = 'https://zuchuat.netlify.app';
const String kZrSourceUrl = 'https://github.com/Sharky7676/rustdesk';
const String kZrLicenceUrl = '$kZrSourceUrl/blob/master/LICENCE';

/// Couleurs de la charte (page 3 du PDF).
class ZrColors {
  ZrColors._();

  static const Color night = Color(0xFF071521);
  static const Color marine = Color(0xFF0B1B2E);
  static const Color marine2 = Color(0xFF12283F);
  static const Color ruleDark = Color(0xFF2A3B4D);
  static const Color cyan = Color(0xFF22D3EE);
  static const Color mint = Color(0xFF5FD0BE);
  static const Color teal = Color(0xFF0E7466);
  static const Color tealDark = Color(0xFF0A5A4F);
  static const Color tealTint = Color(0xFFE2F1EE);
  static const Color ink = Color(0xFF1B232B);
  static const Color graphite = Color(0xFF3A434C);
  static const Color gray = Color(0xFF5B636B);
  static const Color brume = Color(0xFFC9D3DA);
  static const Color lineSoft = Color(0xFFDFE6EC);
  static const Color givre = Color(0xFFE6EDF3);
  static const Color onDark2 = Color(0xFFB9C6D1);
  static const Color perle = Color(0xFFF1F5F9);
  static const Color neige = Color(0xFFF7F9FC);
  static const Color white = Color(0xFFFFFFFF);
}

/// Jeu de couleurs selon le thème clair ou sombre.
class ZrPalette {
  final bool dark;
  final Color bg; // fond de fenêtre
  final Color surface; // cartes, dialogues
  final Color field; // champs de saisie
  final Color border;
  final Color hover;
  final Color title;
  final Color text;
  final Color text2;
  final Color text3;
  final Color accent; // teal sur clair, cyan sur sombre
  final Color onAccent;
  final Color accentTint;
  final Color ok;
  final Color okBg;
  final Color warn;
  final Color warnBg;
  final Color danger;
  final Color dangerBg;
  final Color stop; // bouton « Arrêter »

  const ZrPalette._({
    required this.dark,
    required this.bg,
    required this.surface,
    required this.field,
    required this.border,
    required this.hover,
    required this.title,
    required this.text,
    required this.text2,
    required this.text3,
    required this.accent,
    required this.onAccent,
    required this.accentTint,
    required this.ok,
    required this.okBg,
    required this.warn,
    required this.warnBg,
    required this.danger,
    required this.dangerBg,
    required this.stop,
  });

  static const ZrPalette light = ZrPalette._(
    dark: false,
    bg: ZrColors.perle,
    surface: ZrColors.white,
    field: ZrColors.neige,
    border: ZrColors.brume,
    hover: Color(0xFFE4EBF1),
    title: ZrColors.night,
    text: ZrColors.ink,
    text2: ZrColors.graphite,
    text3: ZrColors.gray,
    accent: ZrColors.teal,
    onAccent: ZrColors.white,
    accentTint: ZrColors.tealTint,
    ok: Color(0xFF166534),
    okBg: Color(0xFFDCFCE7),
    warn: Color(0xFF92400E),
    warnBg: Color(0xFFFEF3C7),
    danger: Color(0xFF991B1B),
    dangerBg: Color(0xFFFEE2E2),
    stop: Color(0xFFB42318),
  );

  static const ZrPalette darkPalette = ZrPalette._(
    dark: true,
    bg: ZrColors.marine,
    surface: ZrColors.marine2,
    field: Color(0xFF0E2236),
    border: ZrColors.ruleDark,
    hover: Color(0xFF1A3350),
    title: ZrColors.white,
    text: ZrColors.givre,
    text2: ZrColors.onDark2,
    text3: Color(0xFF93A4B3),
    accent: ZrColors.cyan,
    onAccent: ZrColors.night,
    accentTint: Color(0xFF123A4A),
    ok: Color(0xFF86EFAC),
    okBg: Color(0xFF123524),
    warn: Color(0xFFFCD34D),
    warnBg: Color(0xFF3B2A0B),
    danger: Color(0xFFFCA5A5),
    dangerBg: Color(0xFF3F1518),
    stop: Color(0xFFD92D20),
  );

  static ZrPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkPalette : light;
}

/// Styles de texte de la charte.
class ZrText {
  ZrText._();

  static TextStyle serif(double size, Color color,
          {FontWeight weight = FontWeight.w600, double height = 1.2}) =>
      TextStyle(
          fontFamily: kZrSerif,
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height);

  static TextStyle sans(double size, Color color,
          {FontWeight weight = FontWeight.w400, double height = 1.35}) =>
      TextStyle(
          fontFamily: kZrSans,
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height);

  static TextStyle mono(double size, Color color,
          {FontWeight weight = FontWeight.w500, double spacing = 0}) =>
      TextStyle(
          fontFamily: kZrMono,
          fontSize: size,
          fontWeight: weight,
          color: color,
          letterSpacing: spacing,
          height: 1.15);

  /// Sur-titre : petites capitales espacées.
  static TextStyle overline(Color color) => TextStyle(
      fontFamily: kZrSans,
      fontSize: 11,
      fontWeight: FontWeight.w600,
      color: color,
      letterSpacing: 1.5,
      height: 1.2);
}

/// Applique la charte au thème d'origine (clair ou sombre) de RustDesk.
ThemeData zrTheme(ThemeData base) {
  final dark = base.brightness == Brightness.dark;
  final p = dark ? ZrPalette.darkPalette : ZrPalette.light;
  final radius8 = BorderRadius.circular(8);
  final shape8 = RoundedRectangleBorder(borderRadius: radius8);
  OutlineInputBorder inputBorder(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: radius8, borderSide: BorderSide(color: c, width: w));
  const buttonText =
      TextStyle(fontFamily: kZrSans, fontWeight: FontWeight.w600);

  return base.copyWith(
    scaffoldBackgroundColor: p.surface,
    cardColor: p.bg,
    hoverColor: p.hover,
    hintColor: p.text3,
    dividerColor: p.border,
    colorScheme: base.colorScheme.copyWith(
      primary: p.accent,
      onPrimary: p.onAccent,
      secondary: p.accent,
      onSecondary: p.onAccent,
      // « background » (fond des volets et de la barre de titre) est réglé dans
      // common.dart : MyTheme.grayBg (clair) et colorScheme sombre.
      surface: p.surface,
      onSurface: p.text,
    ),
    textTheme: base.textTheme
        .apply(fontFamily: kZrSans, bodyColor: p.text, displayColor: p.title),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: kZrSans),
    dialogTheme: base.dialogTheme.copyWith(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.border),
      ),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      filled: true,
      fillColor: p.field,
      hintStyle: TextStyle(color: p.text3),
      border: inputBorder(p.border),
      enabledBorder: inputBorder(p.border),
      focusedBorder: inputBorder(p.accent, 1.6),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        disabledBackgroundColor: p.border,
        disabledForegroundColor: p.text3,
        elevation: 0,
        shape: shape8,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: p.surface,
        foregroundColor: p.text,
        side: BorderSide(color: p.border),
        shape: shape8,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.accent,
        splashFactory: NoSplash.splashFactory,
        shape: shape8,
        textStyle: buttonText,
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.accent,
      selectionColor: p.accent.withOpacity(0.25),
      selectionHandleColor: p.accent,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.accent),
    extensions: <ThemeExtension<dynamic>>[
      ColorThemeExtension(
        border: p.border,
        border2: dark ? ZrColors.onDark2 : ZrColors.gray,
        border3: dark ? Colors.white24 : Colors.black26,
        highlight: p.hover,
        drag_indicator: p.text3,
        shadow: dark ? Colors.black : ZrColors.night,
        errorBannerBg: p.dangerBg,
        me: p.ok,
        toastBg: dark
            ? ZrColors.givre.withOpacity(0.92)
            : ZrColors.night.withOpacity(0.92),
        toastText: dark ? ZrColors.night : ZrColors.white,
        divider: p.border,
      ),
      TabbarTheme(
        selectedTabIconColor: p.accent,
        unSelectedTabIconColor: p.text3,
        selectedTextColor: p.title,
        unSelectedTextColor: p.text2,
        selectedIconColor: p.text,
        unSelectedIconColor: p.text2,
        dividerColor: p.border,
        hoverColor: p.hover,
        closeHoverColor: p.surface,
        selectedTabBackgroundColor: p.surface,
      ),
    ],
  );
}
