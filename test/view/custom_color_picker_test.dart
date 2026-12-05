import 'dart:async';

import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:todo/core/theme/app_theme.dart';
import 'package:todo/view/widgets/color_swatches.dart';

void main() {
  /// Lets [duration] go by a frame at a time, for the dialog's animation.
  Future<void> wait(
    WidgetTester tester, [
    Duration duration = const Duration(seconds: 1),
  ]) async {
    const frame = Duration(milliseconds: 50);
    for (var waited = Duration.zero; waited < duration; waited += frame) {
      await tester.pump(frame);
    }
  }

  // Material's pink opens the picker on its swatches; a colour of the
  // app's own, on its wheel.
  const pink = Color(0xFFE91E63);
  const blue = Color(0xFF2196F3);
  const own = Color(0xFF5856D6);

  /// Whether the page under the picker is dark, which a test can change
  /// while the picker is open.
  late ValueNotifier<bool> dark;

  /// Opens the picker on [color], and gives back what it hands back once
  /// it closes, if it has.
  Future<Color? Function()> open(WidgetTester tester, Color color) async {
    dark = ValueNotifier(false);
    addTearDown(dark.dispose);
    late BuildContext page;
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: dark,
        builder: (context, isDark, child) => MaterialApp(
          theme: AppTheme.getTheme(isDarkMode: isDark),
          home: Builder(
            builder: (context) {
              page = context;
              return const Scaffold(body: SizedBox.expand());
            },
          ),
        ),
      ),
    );
    Color? picked;
    unawaited(
      pickCustomColor(
        page,
        color,
        "Cover Color",
      ).then((color) => picked = color),
    );
    await wait(tester);
    return () => picked;
  }

  /// Picks Material's blue, the sixth of the swatches.
  Future<void> pickBlue(WidgetTester tester) async {
    await tester.tap(find.byType(ColorIndicator).at(5));
    await wait(tester);
  }

  testWidgets("the custom colour picker hands back the colour chosen, or the "
      "one it opened on when it's cancelled or tapped away", (tester) async {
    var picked = await open(tester, pink);
    await pickBlue(tester);
    await tester.tap(find.text("Choose"));
    await wait(tester);
    expect(picked(), blue);

    picked = await open(tester, pink);
    await pickBlue(tester);
    await tester.tap(find.text("Cancel"));
    await wait(tester);
    expect(picked(), pink);

    picked = await open(tester, pink);
    await pickBlue(tester);
    await tester.tapAt(const Offset(10, 10));
    await wait(tester);
    expect(picked(), pink);
  });

  testWidgets("the custom colour picker keeps the colour picked when it's "
      "drawn again, as when the phone turns dark", (tester) async {
    /// Whether the swatch at [index] is ticked: pink's is the second.
    bool ticked(int index) => tester
        .widget<ColorIndicator>(find.byType(ColorIndicator).at(index))
        .isSelected;

    final picked = await open(tester, pink);
    await pickBlue(tester);
    dark.value = true;
    await wait(tester);
    expect(ticked(5), isTrue);
    expect(ticked(1), isFalse);
    await tester.tap(find.text("Choose"));
    await wait(tester);
    expect(picked(), blue);
  });

  testWidgets("the custom colour picker keeps its title and buttons in sight "
      "on a phone on its side, while the picker scrolls between them", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(915, 412);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.reset);
    final picked = await open(tester, own);

    final title = tester.getRect(find.text("Cover Color"));
    final choose = tester.getRect(find.text("Choose"));
    // 24 clear of the status bar and of the navigation bar.
    expect(title.top, greaterThan(24 + 24));
    expect(choose.bottom, lessThan(412 - 24 - 24));
    final picker = find.ancestor(
      of: find.byType(ColorPicker),
      matching: find.byType(Scrollable),
    );
    final room = tester.getRect(picker.first);
    final wheel = tester.getRect(find.byType(ColorWheelPicker));
    // Beside the wheel, which a drag on would turn.
    await tester.dragFrom(
      Offset(room.left + 30, room.center.dy),
      const Offset(0, -150),
    );
    await wait(tester);
    expect(
      tester.getRect(find.byType(ColorWheelPicker)).top,
      lessThan(wheel.top),
    );
    expect(tester.getRect(find.text("Cover Color")), title);
    expect(tester.getRect(find.text("Choose")), choose);

    await tester.tap(find.text("Choose"));
    await wait(tester);
    expect(picked(), own);
  });
}
