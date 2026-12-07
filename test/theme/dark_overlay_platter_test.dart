import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/theme/glass_theme_helpers.dart';

void main() {
  testWidgets('default dark platter remains legible on white and black',
      (tester) async {
    final (surface, platter) = await _resolve(
      tester,
      const GlassThemeData.ios27(brightness: Brightness.dark),
    );
    expect(surface, LiquidGlassSettings.ios27Dark);
    expect(platter.frostOpacity, 1.0);
    expect(platter.rimLight, surface.rimLight);
    expect(platter.glassColor.a, greaterThan(surface.glassColor.a));

    final white = _pathBCenter(platter, 1);
    final black = _pathBCenter(platter, 0);
    expect((white.r * 255).round(), inInclusiveRange(0x36, 0x4A));
    expect((white.g * 255).round(), inInclusiveRange(0x37, 0x4B));
    expect((white.b * 255).round(), inInclusiveRange(0x3C, 0x52));
    expect((black.r * 255).round(), inInclusiveRange(0x16, 0x24));
    expect((black.g * 255).round(), inInclusiveRange(0x17, 0x25));
    expect((black.b * 255).round(), inInclusiveRange(0x1B, 0x2B));
    const foreground = Color(0xFFF4F4F5);
    for (final background in [white, black]) {
      final contrast = (foreground.computeLuminance() + 0.05) /
          (background.computeLuminance() + 0.05);
      expect(contrast, greaterThanOrEqualTo(7));
    }
  });

  testWidgets('light and clear platters retain their tint', (tester) async {
    final (light, lightPlatter) = await _resolve(
      tester,
      const GlassThemeData.ios27(brightness: Brightness.light),
    );
    expect(lightPlatter, light.copyWith(frostOpacity: 1));

    const tint = Color(0x55667788);
    final theme = const GlassThemeData.ios27(brightness: Brightness.dark);
    final (_, clearPlatter) = await _resolve(
      tester,
      theme.copyWith(
        dark: theme.dark.copyWith(
          settings: const GlassThemeSettings(glassColor: tint, frost: 14),
        ),
      ),
      fallback: const LiquidGlassSettings(bodyMode: GlassBodyMode.clear),
    );
    expect(clearPlatter.bodyMode, GlassBodyMode.clear);
    expect(clearPlatter.glassColor, tint);
  });

  testWidgets('dark platter keeps explicit frost and widget overrides',
      (tester) async {
    const theme = GlassThemeData.ios27(brightness: Brightness.dark);
    final (_, platter) = await _resolve(
      tester,
      theme.copyWith(
        dark: theme.dark.copyWith(
          settings: GlassThemeSettings.ios27Dark.copyWith(frostOpacity: 0.25),
        ),
      ),
    );
    expect(platter.frostOpacity, 0.25);
    const explicit = LiquidGlassSettings(glassColor: Color(0x40FF0000));
    final (_, explicitPlatter) =
        await _resolve(tester, theme, explicit: explicit);
    expect(explicitPlatter, same(explicit));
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

Color _pathBCenter(LiquidGlassSettings settings, double background) {
  // AdaptiveGlass transfers bodyShade to ambientStrength. At the centre of a
  // settled, non-elevated dark platter, lightweight_glass.frag has no rim or
  // glow, the tint exceeds simulated frost, and vertCoord is 0.5.
  final ambient = (settings.ambientStrength + settings.bodyShade).clamp(0, 1);
  final darken = (ambient * 0.25 + 0.03 + 0.5 * 0.04).clamp(0, 0.8);
  final tint = settings.glassColor;
  expect(tint.a, greaterThan(0.08 + 0.01));
  // Ambient darkening adds only black coverage. Then Flutter composites the
  // premultiplied shader output over the opaque, natively blurred backdrop.
  final remainder = background * (1 - tint.a) * (1 - darken);
  return Color.from(
    alpha: 1,
    red: tint.r * tint.a + remainder,
    green: tint.g * tint.a + remainder,
    blue: tint.b * tint.a + remainder,
  );
}
