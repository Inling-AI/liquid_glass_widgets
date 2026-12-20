import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/glass_face_optics.dart';
import 'package:liquid_glass_widgets/theme/glass_theme_helpers.dart';

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  testWidgets(
      'ios27Dark keeps GlassDefaults.ios27DarkTint and active face optics on platters',
      (tester) async {
    final (surface, platter) = await _resolve(
      tester,
      const GlassThemeData.ios27(brightness: Brightness.dark),
    );
    expect(surface, LiquidGlassSettings.ios27Dark);
    expect(surface.glassColor, const Color(0x47202124));
    expect(platter.glassColor, const Color(0x47202124));
    expect(platter.frostOpacity, 1.0);
    expect(platter.rimLight, surface.rimLight);
    expect(platter.rimShade, surface.rimShade);
    expect(resolveGlassFaceOptics(platter, 120).isActive, isTrue);
    expect(resolveGlassFaceOptics(surface, 44).isActive, isTrue);
  });

  testWidgets(
      'ios26Dark unmodified overlay platter uses charcoal tint instead of white',
      (tester) async {
    final (_, platter) = await _resolve(
      tester,
      const GlassThemeData.ios26(brightness: Brightness.dark),
    );
    expect(platter.glassColor, const Color(0x991E1F21));
    expect(platter.glassColor.computeLuminance(), lessThan(0.05));
    expect(platter.frostOpacity, 1.0);
  });

  testWidgets(
      'light, clear, explicit widget, and custom theme tints stay untouched',
      (tester) async {
    final (light, lightPlatter) = await _resolve(
      tester,
      const GlassThemeData.ios27(brightness: Brightness.light),
    );
    expect(lightPlatter, light.copyWith(frostOpacity: 1.0));

    const clearTint = Color(0x55667788);
    const darkTheme = GlassThemeData.ios27(brightness: Brightness.dark);
    final (_, clearPlatter) = await _resolve(
      tester,
      darkTheme.copyWith(
        dark: darkTheme.dark.copyWith(
          settings: const GlassThemeSettings(glassColor: clearTint, frost: 14),
        ),
      ),
      fallback: const LiquidGlassSettings(bodyMode: GlassBodyMode.clear),
    );
    expect(clearPlatter.bodyMode, GlassBodyMode.clear);
    expect(clearPlatter.glassColor, clearTint);

    // Custom transparency slider overrides (strong 0.62 / clear 0.04) are not
    // double-tinted or clamped away by resolveSettings.
    for (final customTint in [
      const Color(0x9E1F2024),
      const Color(0x0A202124),
    ]) {
      final (_, sliderPlatter) = await _resolve(
        tester,
        darkTheme.copyWith(
          dark: darkTheme.dark.copyWith(
            settings: GlassThemeSettings.ios27Dark.copyWith(
              glassColor: customTint,
            ),
          ),
        ),
      );
      expect(sliderPlatter.glassColor, customTint);
    }

    const explicit = LiquidGlassSettings(glassColor: Color(0x40FF0000));
    final (_, explicitPlatter) =
        await _resolve(tester, darkTheme, explicit: explicit);
    expect(explicitPlatter, same(explicit));
  });

  testWidgets(
      'rendered ios27Dark menu and circular button over white WKWebView backdrop '
      'maintain smoked charcoal readability and rim highlights',
      (tester) async {
    await tester.runAsync(LightweightLiquidGlass.preWarm);
    addTearDown(LightweightLiquidGlass.resetForTesting);

    Future<ui.Image> capture(Widget scene) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: LiquidGlassWidgets.wrap(
            theme: const GlassThemeData.ios27(brightness: Brightness.dark),
            child: Center(
              child: RepaintBoundary(
                key: key,
                child: SizedBox(width: 280, height: 220, child: scene),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: 3));
      addTearDown(() => image?.dispose());
      return image!;
    }

    Color sampleColor(ui.Image image, ByteData bytes, int lx, int ly) {
      final i = ((ly * 3) * image.width + (lx * 3)) * 4;
      return Color.fromARGB(
        bytes.getUint8(i + 3),
        bytes.getUint8(i),
        bytes.getUint8(i + 1),
        bytes.getUint8(i + 2),
      );
    }

    // 1. Dark menu platter (h = 120 pt) + circular button (44x44 pt) over white.
    final whiteImage = await capture(
      Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFFFFFFFF))),
          Positioned(
            left: 20,
            top: 20,
            width: 180,
            height: 120,
            child: AdaptiveGlass(
              shape: const LiquidRoundedSuperellipse(borderRadius: 28),
              settings: LiquidGlassSettings.ios27Dark.copyWith(
                frostOpacity: 1.0,
              ),
              quality: GlassQuality.premium,
              platformViewBackdrop: true,
              child: const SizedBox.expand(),
            ),
          ),
          const Positioned(
            left: 216,
            top: 58,
            width: 44,
            height: 44,
            child: AdaptiveGlass(
              shape: LiquidOval(),
              settings: LiquidGlassSettings.ios27Dark,
              quality: GlassQuality.premium,
              platformViewBackdrop: true,
              child: SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
    final whiteBytes = (await tester.runAsync(
      () => whiteImage.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;

    const foreground = Color(0xFFF4F4F5);
    final menuWhite = sampleColor(whiteImage, whiteBytes, 110, 80);
    final menuContrast = _contrastRatio(foreground, menuWhite);
    expect(
      menuContrast,
      greaterThanOrEqualTo(4.5),
      reason: 'ios27Dark menu over white must meet WCAG AA '
          '(color=$menuWhite, contrast=${menuContrast.toStringAsFixed(2)})',
    );
    // Still translucent smoked grey (not an opaque black slab).
    expect((menuWhite.r * 255).round(), inInclusiveRange(95, 130));

    final buttonWhite = sampleColor(whiteImage, whiteBytes, 238, 80);
    final buttonContrast = _contrastRatio(foreground, buttonWhite);
    expect(
      buttonContrast,
      greaterThanOrEqualTo(3.0),
      reason: 'ios27Dark 44pt button over white must stay legible '
          '(color=$buttonWhite, contrast=${buttonContrast.toStringAsFixed(2)})',
    );
    expect((buttonWhite.r * 255).round(), inInclusiveRange(115, 152));

    // Verify top/bottom specular rim highlight is measurably brighter than
    // the button interior (31890743 optics preserved).
    final buttonInteriorLuma = buttonWhite.computeLuminance();
    var maxButtonRimLuma = 0.0;
    for (var py = 58 * 3; py <= 64 * 3; py++) {
      final i = (py * whiteImage.width + (238 * 3)) * 4;
      final c = Color.fromARGB(
        whiteBytes.getUint8(i + 3),
        whiteBytes.getUint8(i),
        whiteBytes.getUint8(i + 1),
        whiteBytes.getUint8(i + 2),
      );
      final l = c.computeLuminance();
      if (l > maxButtonRimLuma) maxButtonRimLuma = l;
    }
    expect(
      maxButtonRimLuma,
      greaterThan(buttonInteriorLuma + 0.05),
      reason: 'Expected visible specular rim highlight on dark 44pt button '
          '(interior=$buttonInteriorLuma, maxRim=$maxButtonRimLuma)',
    );

    // 2. Same menu platter over pure black remains deep dark charcoal.
    final blackImage = await capture(
      Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFF000000))),
          Positioned(
            left: 20,
            top: 20,
            width: 180,
            height: 120,
            child: AdaptiveGlass(
              shape: const LiquidRoundedSuperellipse(borderRadius: 28),
              settings: LiquidGlassSettings.ios27Dark.copyWith(
                frostOpacity: 1.0,
              ),
              quality: GlassQuality.premium,
              platformViewBackdrop: true,
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
    final blackBytes = (await tester.runAsync(
      () => blackImage.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    final menuBlack = sampleColor(blackImage, blackBytes, 110, 80);
    expect((menuBlack.r * 255).round(), lessThanOrEqualTo(40));
    expect(_contrastRatio(foreground, menuBlack), greaterThanOrEqualTo(12.0));
  });
}

Future<(LiquidGlassSettings, LiquidGlassSettings)> _resolve(
  WidgetTester tester,
  GlassThemeData theme, {
  LiquidGlassSettings fallback = const LiquidGlassSettings(),
  LiquidGlassSettings? explicit,
}) async {
  late LiquidGlassSettings surface;
  late LiquidGlassSettings platter;
  await tester.pumpWidget(
    GlassTheme(
      data: theme,
      child: Builder(builder: (context) {
        surface =
            GlassThemeHelpers.resolveSettings(context, fallback: fallback);
        platter = GlassThemeHelpers.resolveSettings(
          context,
          fallback: fallback,
          explicit: explicit,
          isOverlayPlatter: true,
        );
        return const SizedBox.shrink();
      }),
    ),
  );
  return (surface, platter);
}
