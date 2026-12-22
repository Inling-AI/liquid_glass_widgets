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
      'non-PlatformView dark presets remain identical to upstream v1.32.1 defaults',
      (tester) async {
    expect(LiquidGlassSettings.ios27Dark.glassColor, const Color(0x1FFFFFFF));
    expect(LiquidGlassSettings.ios27Dark.frostWeight, 1.0);
    expect(LiquidGlassSettings.ios27Dark.frostOpacity, 0.5);
    expect(GlassThemeSettings.ios27Dark.glassColor, const Color(0x1FFFFFFF));
    expect(GlassThemeSettings.ios27Dark.frostWeight, 1.0);
    expect(GlassThemeSettings.ios27Dark.frostOpacity, 0.5);
    expect(
      GlassThemeVariant.minimalDark.settings!.glassColor,
      const Color(0x1FFFFFFF),
    );

    final (ios27Surface, ios27Platter) = await _resolve(
      tester,
      const GlassThemeData.ios27(brightness: Brightness.dark),
    );
    expect(ios27Surface, LiquidGlassSettings.ios27Dark);
    expect(ios27Platter.glassColor, const Color(0x1FFFFFFF));
    expect(ios27Platter.frostOpacity, 1.0);
    expect(resolveGlassFaceOptics(ios27Platter, 120).isActive, isTrue);

    final (_, ios26Platter) = await _resolve(
      tester,
      const GlassThemeData.ios26(brightness: Brightness.dark),
    );
    expect(ios26Platter.glassColor, LiquidGlassSettings.ios26Dark.glassColor);

    // AdaptiveGlass with platformViewBackdrop == false leaves ios27Dark untouched.
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: LiquidGlassWidgets.wrap(
          theme: const GlassThemeData.ios27(brightness: Brightness.dark),
          child: const AdaptiveGlass(
            shape: LiquidRoundedSuperellipse(borderRadius: 24),
            settings: LiquidGlassSettings.ios27Dark,
            quality: GlassQuality.standard,
            platformViewBackdrop: false,
            allowElevation: false,
            child: SizedBox(width: 160, height: 100),
          ),
        ),
      ),
    );
    await tester.pump();
    final lw = tester.widget<LightweightLiquidGlass>(
      find.byType(LightweightLiquidGlass),
    );
    expect(lw.settings!.glassColor, const Color(0x1FFFFFFF));
  });

  testWidgets(
      'platformViewBackdrop dark AdaptiveGlass grounds white and mid-grey low-chroma tints while preserving strong dark, chromatic, clear, and light tints',
      (tester) async {
    Future<Color> resolveGlassColor({
      required Brightness brightness,
      required LiquidGlassSettings settings,
      bool allowElevation = false,
      bool platformViewBackdrop = true,
      GlassQuality quality = GlassQuality.premium,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: brightness == Brightness.dark
              ? ThemeData.dark()
              : ThemeData.light(),
          home: LiquidGlassWidgets.wrap(
            theme: GlassThemeData.ios27(brightness: brightness),
            child: AdaptiveGlass(
              shape: const LiquidRoundedSuperellipse(borderRadius: 24),
              settings: settings,
              quality: quality,
              allowElevation: allowElevation,
              platformViewBackdrop: platformViewBackdrop,
              child: const SizedBox(width: 120, height: 48),
            ),
          ),
        ),
      );
      await tester.pump();
      return tester
          .widget<LightweightLiquidGlass>(find.byType(LightweightLiquidGlass))
          .settings!
          .glassColor;
    }

    // White-based dark presets and mid-slider white/grey interpolations are
    // continuously grounded to charcoal with readability alpha floors.
    expect(
      await resolveGlassColor(
        brightness: Brightness.dark,
        settings: LiquidGlassSettings.ios27Dark,
        allowElevation: false,
      ),
      const Color(0xFF1E1F21).withValues(alpha: 0.50),
    );
    expect(
      await resolveGlassColor(
        brightness: Brightness.dark,
        settings: LiquidGlassSettings.ios27Dark,
        allowElevation: true,
      ),
      const Color(0xFF202124).withValues(alpha: 0.30),
    );
    expect(
      await resolveGlassColor(
        brightness: Brightness.dark,
        settings: LiquidGlassSettings.ios26Dark,
        allowElevation: false,
      ),
      const Color(0xFF1E1F21).withValues(alpha: 0.50),
    );
    for (final thinOrGreyTint in [
      const Color(0x0AFFFFFF),
      const Color(0x668F9092),
    ]) {
      final grounded = await resolveGlassColor(
        brightness: Brightness.dark,
        settings: LiquidGlassSettings.ios27Dark.copyWith(
          glassColor: thinOrGreyTint,
        ),
        allowElevation: false,
      );
      expect(grounded.computeLuminance(), lessThan(0.05));
      expect(grounded.a, closeTo(0.50, 1e-3));
    }

    // Stronger dark charcoal tints (> floor alpha) pass through monotonically.
    expect(
      await resolveGlassColor(
        brightness: Brightness.dark,
        settings: LiquidGlassSettings.ios27Dark.copyWith(
          glassColor: const Color(0xAD1F2024),
        ),
        allowElevation: false,
      ),
      const Color(0xAD1F2024),
    );

    // Light mode, clear mode, and chromatic tints stay untouched.
    expect(
      await resolveGlassColor(
        brightness: Brightness.light,
        settings: LiquidGlassSettings.ios27Light,
      ),
      LiquidGlassSettings.ios27Light.glassColor,
    );
    expect(
      await resolveGlassColor(
        brightness: Brightness.dark,
        settings: LiquidGlassSettings.ios27Dark.copyWith(
          bodyMode: GlassBodyMode.clear,
        ),
      ),
      LiquidGlassSettings.ios27Dark.glassColor,
    );
    for (final chromaticTint in [
      const Color(0x40FF0000),
      const Color(0xD90088FF),
    ]) {
      expect(
        await resolveGlassColor(
          brightness: Brightness.dark,
          settings: LiquidGlassSettings.ios27Dark.copyWith(
            glassColor: chromaticTint,
          ),
        ),
        chromaticTint,
      );
    }
  });

  testWidgets(
      'rendered platformViewBackdrop dark menu and circular button over white '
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

    // 1. Dark menu platter (allowElevation: false, h = 120 pt) + 44x44 circular
    // button (allowElevation: true, LiquidOval) over pure white WKWebView.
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
              allowElevation: false,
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
              allowElevation: true,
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
      greaterThanOrEqualTo(3.5),
      reason: 'platformViewBackdrop dark menu over white must remain legible '
          '(color=$menuWhite, contrast=${menuContrast.toStringAsFixed(2)})',
    );
    // Still translucent smoked grey (not an opaque black slab).
    expect((menuWhite.r * 255).round(), inInclusiveRange(115, 145));

    final buttonWhite = sampleColor(whiteImage, whiteBytes, 238, 80);
    final buttonContrast = _contrastRatio(foreground, buttonWhite);
    expect(
      buttonContrast,
      greaterThanOrEqualTo(2.0),
      reason: 'platformViewBackdrop dark 44pt button over white should match '
          'airy translucent Safari glass '
          '(color=$buttonWhite, contrast=${buttonContrast.toStringAsFixed(2)})',
    );
    expect((buttonWhite.r * 255).round(), inInclusiveRange(155, 182));

    // Verify top specular rim highlight is measurably brighter than interior.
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
              allowElevation: false,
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
