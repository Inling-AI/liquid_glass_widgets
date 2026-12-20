// Coverage-targeted tests for the platformViewBackdrop feature.
// Targets:
//   - adaptive_glass.dart: the canUsePremiumShader condition operands
//     (!platformViewBackdrop / quality / _canUseImpeller) and the grouped()
//     platformViewBackdrop pass-through.
//   - searchable_bottom_bar_internal.dart: the moving indicator's backgroundKey
//     `_iconLayerKey` branch, only taken when platformViewBackdrop is true.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../shared/test_helpers.dart';

Widget _wrap(Widget child) => MaterialApp(
      home: Scaffold(body: LiquidGlassWidgets.wrap(child: child)),
    );

final _tabs = [
  const GlassTab(label: 'Home', icon: Icon(Icons.home)),
  const GlassTab(label: 'Map', icon: Icon(Icons.map)),
];

void main() {
  group('platformViewBackdrop', () {
    testWidgets(
        'premium AdaptiveGlass evaluates the full canUsePremiumShader condition',
        (tester) async {
      // platformViewBackdrop defaults false → the local checks (!kIsWeb,
      // !platformViewBackdrop, quality == premium) all evaluate, then
      // _canUseImpeller — so every operand line executes under `flutter test`.
      await tester.pumpWidget(_wrap(const SizedBox(
        width: 200,
        height: 100,
        child: AdaptiveGlass(
          shape: LiquidRoundedSuperellipse(borderRadius: 20),
          settings: LiquidGlassSettings(blur: 5),
          quality: GlassQuality.premium,
          child: SizedBox.expand(),
        ),
      )));
      await tester.pump();
      expect(find.byType(AdaptiveGlass), findsOneWidget);
    });

    testWidgets('AdaptiveGlass.grouped forwards platformViewBackdrop',
        (tester) async {
      await tester.pumpWidget(_wrap(
        AdaptiveGlass.grouped(
          shape: const LiquidRoundedSuperellipse(borderRadius: 20),
          quality: GlassQuality.premium,
          platformViewBackdrop: true,
          child: const SizedBox(width: 200, height: 100),
        ),
      ));
      await tester.pump();
      expect(find.byType(AdaptiveGlass), findsWidgets);
    });

    testWidgets(
        'GlassTabBar.searchable(platformViewBackdrop) refracts the icon layer',
        (tester) async {
      // Exercises the indicator's `backgroundKey: platformViewBackdrop ?
      // _iconLayerKey : widget.backgroundKey` branch plus the background
      // grouped() pass-throughs and the search pill.
      await tester.pumpWidget(createTestApp(
        child: SizedBox(
          height: 90,
          width: 400,
          child: GlassTabBar.searchable(
            tabs: _tabs,
            selectedIndex: 0,
            onTabSelected: (_) {},
            searchConfig: GlassSearchBarConfig(onSearchToggle: (_) {}),
            quality: GlassQuality.premium,
            platformViewBackdrop: true,
          ),
        ),
      ));
      await tester.pump();
      expect(find.byType(GlassTabBar), findsOneWidget);
    });

    testWidgets(
        'GlassTabBar.bottom(platformViewBackdrop) refracts the icon layer',
        (tester) async {
      // Exercises the TabIndicator's `backgroundKey: platformViewBackdrop ?
      // _iconLayerKey : widget.backgroundKey` branch plus the
      // AdaptiveLiquidGlassLayer plumbing we added for API parity.
      await tester.pumpWidget(createTestApp(
        child: SizedBox(
          height: 90,
          width: 400,
          child: GlassTabBar.bottom(
            tabs: _tabs,
            selectedIndex: 0,
            onTabSelected: (_) {},
            quality: GlassQuality.premium,
            platformViewBackdrop: true,
          ),
        ),
      ));
      await tester.pump();
      expect(find.byType(GlassTabBar), findsOneWidget);
    });

    testWidgets(
        'GlassContainer(platformViewBackdrop) forwards to AdaptiveGlass',
        (tester) async {
      // The flag threads GlassContainer → AdaptiveGlass, forcing the
      // BackdropFilter fallback path even at premium quality.
      await tester.pumpWidget(_wrap(const SizedBox(
        width: 200,
        height: 100,
        child: GlassContainer(
          useOwnLayer: true,
          quality: GlassQuality.premium,
          platformViewBackdrop: true,
          settings: LiquidGlassSettings(blur: 5),
          child: SizedBox.expand(),
        ),
      )));
      await tester.pump();
      expect(find.byType(GlassContainer), findsWidgets);
    });

    testWidgets('GlassIconButton(platformViewBackdrop) forwards to GlassButton',
        (tester) async {
      // The flag threads GlassIconButton → GlassButton → AdaptiveGlass.
      await tester.pumpWidget(_wrap(
        GlassIconButton(
          icon: const Icon(Icons.add),
          onPressed: () {},
          useOwnLayer: true,
          quality: GlassQuality.premium,
          platformViewBackdrop: true,
        ),
      ));
      await tester.pump();
      expect(find.byType(GlassIconButton), findsWidgets);
    });

    testWidgets('GlassMenu(platformViewBackdrop) builds and opens',
        (tester) async {
      // The flag threads GlassMenu → AdaptiveLiquidGlassLayer (and the morph
      // blob GlassContainers) once the morphing overlay is shown.
      await tester.pumpWidget(_wrap(
        GlassMenu(
          quality: GlassQuality.premium,
          platformViewBackdrop: true,
          trigger: const Icon(Icons.more_vert),
          items: [
            GlassMenuItem(title: 'One', onTap: () {}),
            GlassMenuItem(title: 'Two', onTap: () {}),
          ],
        ),
      ));
      await tester.pump();
      expect(find.byType(GlassMenu), findsWidgets);

      // Open the menu so the AdaptiveLiquidGlassLayer in the overlay builds
      // with the forwarded flag.
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(GlassMenu), findsWidgets);
    });

    testWidgets(
        'platformViewBackdrop routes non-minimal glass to LightweightLiquidGlass '
        'with null backdropKey, plain ImageFilter.blur, and frost-scaled sigma (#589)',
        (tester) async {
      await tester.runAsync(LightweightLiquidGlass.preWarm);
      addTearDown(LightweightLiquidGlass.resetForTesting);

      List<BackdropFilterLayer> findBackdropLayers(Layer? root) {
        final found = <BackdropFilterLayer>[];
        void visit(Layer? node) {
          if (node == null) return;
          if (node is BackdropFilterLayer) found.add(node);
          if (node is ContainerLayer) {
            var child = node.firstChild;
            while (child != null) {
              visit(child);
              child = child.nextSibling;
            }
          }
        }

        visit(root);
        return found;
      }

      for (final quality in [GlassQuality.premium, GlassQuality.standard]) {
        for (final (label, settings) in [
          ('ios27Light', LiquidGlassSettings.ios27Light),
          ('ios27Dark', LiquidGlassSettings.ios27Dark),
          ('ios26Light', LiquidGlassSettings.ios26Light),
        ]) {
          await tester.pumpWidget(_wrap(GlassBackdropGroup(
            child: SizedBox(
              width: 120,
              height: 48,
              child: GlassButton(
                icon: const Icon(Icons.map),
                onTap: () {},
                useOwnLayer: true,
                quality: quality,
                platformViewBackdrop: true,
                settings: settings,
              ),
            ),
          )));
          await tester.pump();

          final lw = tester.widget<LightweightLiquidGlass>(
            find.byType(LightweightLiquidGlass),
          );
          expect(
            lw.platformViewBackdrop,
            isTrue,
            reason:
                '$label ($quality) over PlatformView must route to LightweightLiquidGlass',
          );
          expect(
            lw.settings!.blur,
            closeTo(settings.frost * settings.frostOpacity, 1e-4),
            reason:
                '$label ($quality) over PlatformView should promote frost*frostOpacity',
          );
          expect(
            find.byType(BackdropFilter),
            findsNothing,
            reason:
                '$label ($quality) over PlatformView must not degrade to _FrostedFallback',
          );

          final layers = findBackdropLayers(
            tester.binding.renderViews.first.debugLayer,
          );
          expect(layers, isNotEmpty);
          final desc = layers.last.filter.toString();
          expect(
            desc,
            contains('ImageFilter.blur('),
            reason:
                '$label ($quality) over PlatformView must push a plain blur layer',
          );
          expect(
            desc,
            isNot(contains('compose')),
            reason:
                '$label ($quality) over PlatformView must not wrap blur in ImageFilter.compose (flutter#138443)',
          );
          expect(
            layers.last.backdropKey,
            isNull,
            reason:
                '$label ($quality) over PlatformView must clear shared backdropKey',
          );
          final match = RegExp(r'ImageFilter\.blur\(([^,]+),').firstMatch(desc);
          expect(match, isNotNull);
          final sigmaX = double.parse(match!.group(1)!);
          expect(
            sigmaX,
            closeTo(settings.frost * settings.frostOpacity, 1e-4),
          );
        }
      }

      // Minimal quality still uses _FrostedFallback with plain blur over a PlatformView.
      await tester.pumpWidget(_wrap(const SizedBox(
        width: 120,
        height: 48,
        child: GlassContainer(
          useOwnLayer: true,
          quality: GlassQuality.minimal,
          platformViewBackdrop: true,
          settings: LiquidGlassSettings.ios27Light,
          child: SizedBox.expand(),
        ),
      )));
      await tester.pump();
      final minimalPlatformBackdrop = tester.widget<BackdropFilter>(
        find.byType(BackdropFilter),
      );
      expect(
        minimalPlatformBackdrop.filter.toString(),
        contains('ImageFilter.blur('),
      );
      expect(
        minimalPlatformBackdrop.filter.toString(),
        isNot(contains('compose')),
      );

      // Non-PlatformView minimal fallback still composes saturation when != 1.
      await tester.pumpWidget(_wrap(const SizedBox(
        width: 120,
        height: 48,
        child: GlassContainer(
          useOwnLayer: true,
          quality: GlassQuality.minimal,
          platformViewBackdrop: false,
          settings: LiquidGlassSettings.ios27Light,
          child: SizedBox.expand(),
        ),
      )));
      await tester.pump();
      final minimalBackdrop = tester.widget<BackdropFilter>(
        find.byType(BackdropFilter),
      );
      expect(minimalBackdrop.filter.toString(), contains('compose'));
    });

    testWidgets(
        'premium LiquidOval with platformViewBackdrop clips via finite ClipRRect off-web',
        (tester) async {
      await tester.pumpWidget(_wrap(const SizedBox(
        width: 48,
        height: 48,
        child: AdaptiveGlass(
          shape: LiquidOval(),
          settings: LiquidGlassSettings.ios27Light,
          quality: GlassQuality.premium,
          platformViewBackdrop: true,
          child: SizedBox.expand(),
        ),
      )));
      await tester.pump();

      expect(find.byType(LightweightLiquidGlass), findsOneWidget);
      final clipRRect = tester.widget<ClipRRect>(find.byType(ClipRRect).first);
      expect(
        clipRRect.borderRadius,
        BorderRadius.circular(GlassDefaults.capsuleRadius),
      );
      expect(find.byType(ClipOval), findsNothing);
    });

    testWidgets(
        'ios27Light platformViewBackdrop renders visible rim hairline over pure white',
        (tester) async {
      await tester.runAsync(LightweightLiquidGlass.preWarm);
      addTearDown(LightweightLiquidGlass.resetForTesting);

      final boundaryKey = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: LiquidGlassWidgets.wrap(
            theme: const GlassThemeData.ios27(),
            child: Center(
              child: RepaintBoundary(
                key: boundaryKey,
                child: SizedBox(
                  width: 240,
                  height: 160,
                  child: Stack(
                    children: [
                      const Positioned.fill(
                        child: ColoredBox(color: Color(0xFFFFFFFF)),
                      ),
                      Positioned(
                        left: 40,
                        top: 20,
                        width: 160,
                        height: 120,
                        child: AdaptiveGlass(
                          shape: const LiquidRoundedSuperellipse(
                            borderRadius: 24,
                          ),
                          settings: LiquidGlassSettings.ios27Light.copyWith(
                            frostOpacity: 1.0,
                          ),
                          quality: GlassQuality.premium,
                          platformViewBackdrop: true,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: 3));
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => image?.dispose());

      final data = bytes!.buffer.asUint8List();
      final width = image!.width;
      int lumaAtPx(int px, int py) {
        final i = (py * width + px) * 4;
        return (0.2126 * data[i] + 0.7152 * data[i + 1] + 0.0722 * data[i + 2])
            .round();
      }

      // Sample interior (x=120pt -> 360px, y=80pt -> 240px) and scan across
      // the left vertical edge (x=39..43pt -> 117..129px, y=80pt -> 240px).
      final interiorLuma = lumaAtPx(360, 240);
      var minEdgeLuma = 255;
      for (var px = 117; px <= 129; px++) {
        final l = lumaAtPx(px, 240);
        if (l < minEdgeLuma) minEdgeLuma = l;
      }
      expect(
        interiorLuma - minEdgeLuma,
        greaterThanOrEqualTo(30),
        reason: 'Expected crisp iOS 27.2 hairline edge contrast over white '
            '(interior=$interiorLuma, edge=$minEdgeLuma)',
      );
    });

    testWidgets(
        'GlassMenu with platformViewBackdrop preserves LightweightLiquidGlass '
        'and overlay frost blur', (tester) async {
      await tester.runAsync(LightweightLiquidGlass.preWarm);
      addTearDown(LightweightLiquidGlass.resetForTesting);

      final controller = GlassMenuController();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Scaffold(
            body: LiquidGlassWidgets.wrap(
              theme: const GlassThemeData.ios27(),
              child: Center(
                child: GlassMenu(
                  controller: controller,
                  quality: GlassQuality.premium,
                  platformViewBackdrop: true,
                  trigger: const SizedBox(width: 44, height: 44),
                  items: [
                    GlassMenuItem(title: 'Share', onTap: () {}),
                    GlassMenuItem(title: 'Add Bookmark', onTap: () {}),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      controller.open();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      final lightweightWidgets = tester
          .widgetList<LightweightLiquidGlass>(
            find.byType(LightweightLiquidGlass),
          )
          .where((w) => w.platformViewBackdrop)
          .toList();
      expect(lightweightWidgets, isNotEmpty);
      expect(
        lightweightWidgets.first.settings!.blur,
        closeTo(LiquidGlassSettings.ios27Light.frost, 1e-4),
        reason: 'GlassMenu overlay platter promotes frostOpacity to 1.0',
      );
    });

    testWidgets(
        'GlassTextField.search forwards platformViewBackdrop to LightweightLiquidGlass',
        (tester) async {
      await tester.pumpWidget(_wrap(const SizedBox(
        width: 240,
        child: GlassTextField.search(
          useOwnLayer: true,
          quality: GlassQuality.premium,
          platformViewBackdrop: true,
        ),
      )));
      await tester.pump();

      final lw = tester.widget<LightweightLiquidGlass>(
        find.byType(LightweightLiquidGlass),
      );
      expect(lw.platformViewBackdrop, isTrue);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets(
        'GlassContextMenu forwards platformViewBackdrop to platter card with ClipRRect',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Scaffold(
            body: LiquidGlassWidgets.wrap(
              theme: const GlassThemeData.ios27(),
              child: Center(
                child: Builder(
                  builder: (context) => GestureDetector(
                    onTap: () => showGlassContextMenu<void>(
                      context: context,
                      targetRect: const Rect.fromLTWH(40, 100, 120, 44),
                      platformViewBackdrop: true,
                      actions: [
                        GlassContextMenuAction(
                          onPressed: () {},
                          child: const Text('Copy'),
                        ),
                      ],
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      final platterCards = find.byWidgetPredicate(
        (widget) => widget is GlassContainer && widget.platformViewBackdrop,
      );
      expect(platterCards, findsWidgets);
      expect(
        find.descendant(
          of: platterCards,
          matching: find.byType(ClipRRect),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: platterCards,
          matching: find.byType(ClipRSuperellipse),
        ),
        findsNothing,
      );
    });
  });
}
