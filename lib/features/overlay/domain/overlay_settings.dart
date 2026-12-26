import 'package:flutter/material.dart';

enum StudioTemplate {
  classic('Classic'),
  map('Map Pin'),
  metrics('Field Metrics'),
  site('Site Log'),
  minimal('Minimal Time'),
  sheet('Project Sheet');

  const StudioTemplate(this.label);
  final String label;
  static StudioTemplate parse(String? name) =>
      values.where((v) => v.name == name).firstOrNull ?? classic;
}

enum CoordinateFormat { decimal, dms }

enum AppLanguage { auto, en, de, ru, hi, es, fr, pt, it }

/// White and black are the permanent free overlay palette. Keeping this rule
/// next to [OverlaySettings] makes both the picker and capture-time enforcement
/// use exactly the same definition.
bool isFreeOverlayColor(Color color) {
  final value = color.toARGB32();
  return value == Colors.white.toARGB32() || value == Colors.black.toARGB32();
}

class OverlaySettings {
  final Color backgroundColor;
  final Color textColor;
  final double backgroundOpacity;
  final bool showDateTime;
  final bool showCoordinates;
  final bool showAltitude;
  final bool showDirection;
  final bool showNote;
  final bool showWeather;
  final bool showHumidity;
  final bool showAir;
  final bool showPressure;
  final StudioTemplate template;
  final bool studioCompany;
  final bool satelliteMap;
  final bool studioCustomColors;

  // Retain saved swatches when switching backgrounds or losing access to a
  // premium swatch. Only the rendered ink changes for unreadable combinations.
  Color get studioInk {
    final bg = backgroundColor.computeLuminance();
    final fg = textColor.computeLuminance();
    final contrast =
        bg > fg ? (bg + .05) / (fg + .05) : (fg + .05) / (bg + .05);
    if (contrast >= 3.0) return textColor;
    return bg > .179 ? Colors.black : Colors.white;
  }

  static const minStudioScale = .60;
  static const maxStudioScale = 1.15;
  static double validStudioScale(num? value) => value == null || !value.isFinite
      ? 1.0
      : value.clamp(minStudioScale, maxStudioScale).toDouble();
  final double studioScale;
  final String? studioLogoPath;
  final String studioTitle;
  final String teamLine;
  // Render-only cache reference, never persisted as a user preference.
  final String? studioMapPath;
  bool get usesStudio => template != StudioTemplate.classic;
  bool get showSeparateBrand => !usesStudio || watermarkPresetIndex != 0;

  final int watermarkPresetIndex;
  final String watermarkText;
  final String? watermarkLogoPath;
  final bool watermarkShowLogo;
  final String watermarkText2;
  final String? watermarkLogoPath2;
  final bool watermarkShowLogo2;

  final CoordinateFormat coordinateFormat;
  final AppLanguage language;
  final bool use24HourTime;

  const OverlaySettings({
    this.backgroundColor = Colors.white,
    this.textColor = Colors.black,
    this.backgroundOpacity = 0.85,
    this.showDateTime = true,
    this.showCoordinates = true,
    this.showAltitude = true,
    this.showDirection = true,
    this.showNote = true,
    this.showWeather = false,
    this.showHumidity = false,
    this.showAir = false,
    this.showPressure = false,
    this.template = StudioTemplate.classic,
    this.studioCompany = false,
    this.satelliteMap = false,
    this.studioCustomColors = false,
    this.studioScale = 1.0,
    this.studioLogoPath,
    this.studioTitle = '',
    this.teamLine = '',
    this.studioMapPath,
    this.watermarkPresetIndex = 0,
    this.watermarkText = '',
    this.watermarkLogoPath,
    this.watermarkShowLogo = true,
    this.watermarkText2 = '',
    this.watermarkLogoPath2,
    this.watermarkShowLogo2 = true,
    this.coordinateFormat = CoordinateFormat.decimal,
    this.language = AppLanguage.auto,
    this.use24HourTime = true,
  });

  factory OverlaySettings.fromJson(Map<String, dynamic> json) {
    return OverlaySettings(
      backgroundColor:
          Color(json['backgroundColor'] as int? ?? Colors.white.toARGB32()),
      textColor: Color(json['textColor'] as int? ?? Colors.black.toARGB32()),
      backgroundOpacity:
          (json['backgroundOpacity'] as num?)?.toDouble() ?? 0.85,
      showDateTime: json['showDateTime'] as bool? ?? true,
      showCoordinates: json['showCoordinates'] as bool? ?? true,
      showAltitude: json['showAltitude'] as bool? ?? true,
      showDirection: json['showDirection'] as bool? ?? true,
      showNote: json['showNote'] as bool? ?? true,
      showWeather: json['showWeather'] as bool? ?? false,
      showHumidity: json['showHumidity'] as bool? ?? false,
      showAir: json['showAir'] as bool? ?? false,
      showPressure: json['showPressure'] as bool? ?? false,
      template: StudioTemplate.parse(json['template'] as String?),
      studioCompany: json['studioCompany'] == true,
      satelliteMap: json['satelliteMap'] == true,
      studioCustomColors: json['studioCustomColors'] == true,
      studioScale: validStudioScale(
          json['studioScale'] is num ? json['studioScale'] as num : null),
      studioLogoPath: json['studioLogoPath'] as String?,
      teamLine: json['teamLine'] as String? ?? '',
      studioTitle: json['studioTitle'] as String? ?? '',
      studioMapPath: json['studioMapPath'] as String?,
      watermarkPresetIndex:
          ((json['watermarkPresetIndex'] as num?)?.toInt() ?? 0)
              .clamp(0, 2)
              .toInt(),
      watermarkText: json['watermarkText'] as String? ?? '',
      watermarkLogoPath: json['watermarkLogoPath'] as String?,
      watermarkShowLogo: json['watermarkShowLogo'] as bool? ?? true,
      watermarkText2: json['watermarkText2'] as String? ?? '',
      watermarkLogoPath2: json['watermarkLogoPath2'] as String?,
      watermarkShowLogo2: json['watermarkShowLogo2'] as bool? ?? true,
      coordinateFormat: CoordinateFormat.values[
          (json['coordinateFormat'] as int? ?? CoordinateFormat.decimal.index)
              .clamp(0, CoordinateFormat.values.length - 1)
              .toInt()],
      language: AppLanguage.values[
          (json['language'] as int? ?? AppLanguage.auto.index)
              .clamp(0, AppLanguage.values.length - 1)
              .toInt()],
      use24HourTime: json['use24HourTime'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'backgroundColor': backgroundColor.toARGB32(),
      'textColor': textColor.toARGB32(),
      'backgroundOpacity': backgroundOpacity,
      'showDateTime': showDateTime,
      'showCoordinates': showCoordinates,
      'showAltitude': showAltitude,
      'showDirection': showDirection,
      'showNote': showNote,
      'showWeather': showWeather,
      'showHumidity': showHumidity,
      'showAir': showAir,
      'showPressure': showPressure,
      if (usesStudio) ...{
        'template': template.name,
        'studioCompany': studioCompany,
        if (satelliteMap) 'satelliteMap': true,
        if (studioCustomColors) 'studioCustomColors': true,
        if (studioScale != 1.0) 'studioScale': studioScale,
        'studioLogoPath': studioLogoPath,
        'studioTitle': studioTitle,
        if (teamLine.isNotEmpty) 'teamLine': teamLine,
        'studioMapPath': studioMapPath,
      },
      'watermarkPresetIndex': watermarkPresetIndex,
      'watermarkText': watermarkText,
      'watermarkLogoPath': watermarkLogoPath,
      'watermarkShowLogo': watermarkShowLogo,
      'watermarkText2': watermarkText2,
      'watermarkLogoPath2': watermarkLogoPath2,
      'watermarkShowLogo2': watermarkShowLogo2,
      'coordinateFormat': coordinateFormat.index,
      'language': language.index,
      'use24HourTime': use24HourTime,
    };
  }

  OverlaySettings copyWith({
    Color? backgroundColor,
    Color? textColor,
    double? backgroundOpacity,
    bool? showDateTime,
    bool? showCoordinates,
    bool? showAltitude,
    bool? showDirection,
    bool? showNote,
    bool? showWeather,
    bool? showHumidity,
    bool? showAir,
    bool? showPressure,
    StudioTemplate? template,
    bool? studioCompany,
    bool? satelliteMap,
    bool? studioCustomColors,
    double? studioScale,
    String? studioLogoPath,
    bool clearStudioLogo = false,
    String? studioTitle,
    String? teamLine,
    String? studioMapPath,
    int? watermarkPresetIndex,
    String? watermarkText,
    String? watermarkLogoPath,
    bool clearWatermarkLogoPath = false,
    bool? watermarkShowLogo,
    String? watermarkText2,
    String? watermarkLogoPath2,
    bool clearWatermarkLogoPath2 = false,
    bool? watermarkShowLogo2,
    CoordinateFormat? coordinateFormat,
    AppLanguage? language,
    bool? use24HourTime,
  }) {
    return OverlaySettings(
      backgroundColor: backgroundColor ?? this.backgroundColor,
      textColor: textColor ?? this.textColor,
      backgroundOpacity: backgroundOpacity ?? this.backgroundOpacity,
      showDateTime: showDateTime ?? this.showDateTime,
      showCoordinates: showCoordinates ?? this.showCoordinates,
      showAltitude: showAltitude ?? this.showAltitude,
      showDirection: showDirection ?? this.showDirection,
      showNote: showNote ?? this.showNote,
      showWeather: showWeather ?? this.showWeather,
      showHumidity: showHumidity ?? this.showHumidity,
      showAir: showAir ?? this.showAir,
      showPressure: showPressure ?? this.showPressure,
      template: template ?? this.template,
      studioCompany: studioCompany ?? this.studioCompany,
      satelliteMap: satelliteMap ?? this.satelliteMap,
      studioCustomColors: studioCustomColors ?? this.studioCustomColors,
      studioScale: validStudioScale(studioScale ?? this.studioScale),
      studioLogoPath:
          clearStudioLogo ? null : studioLogoPath ?? this.studioLogoPath,
      teamLine: teamLine ?? this.teamLine,
      studioTitle: studioTitle ?? this.studioTitle,
      studioMapPath: studioMapPath ?? this.studioMapPath,
      watermarkPresetIndex: (watermarkPresetIndex ?? this.watermarkPresetIndex)
          .clamp(0, 2)
          .toInt(),
      watermarkText: watermarkText ?? this.watermarkText,
      watermarkLogoPath: clearWatermarkLogoPath
          ? null
          : (watermarkLogoPath ?? this.watermarkLogoPath),
      watermarkShowLogo: watermarkShowLogo ?? this.watermarkShowLogo,
      watermarkText2: watermarkText2 ?? this.watermarkText2,
      watermarkLogoPath2: clearWatermarkLogoPath2
          ? null
          : (watermarkLogoPath2 ?? this.watermarkLogoPath2),
      watermarkShowLogo2: watermarkShowLogo2 ?? this.watermarkShowLogo2,
      coordinateFormat: coordinateFormat ?? this.coordinateFormat,
      language: language ?? this.language,
      use24HourTime: use24HourTime ?? this.use24HourTime,
    );
  }

  String get activeWatermarkText {
    if (watermarkPresetIndex == 1) return watermarkText;
    if (watermarkPresetIndex == 2) return watermarkText2;
    return 'SurveyCam';
  }

  String? get activeWatermarkLogoPath {
    if (watermarkPresetIndex == 1) return watermarkLogoPath;
    if (watermarkPresetIndex == 2) return watermarkLogoPath2;
    return null;
  }

  bool get activeWatermarkShowLogo {
    if (watermarkPresetIndex == 1) return watermarkShowLogo;
    if (watermarkPresetIndex == 2) return watermarkShowLogo2;
    return true;
  }
}
