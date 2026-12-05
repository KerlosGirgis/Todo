import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:todo/core/theme/app_theme.dart';
import 'package:todo/view/widgets/form_dialog.dart';
import 'package:todo/view/widgets/profile_button.dart';

void main() {
  /// Lets [duration] go by a frame at a time, for the dialog's animation: a
  /// field's blinking cursor never lets the frames settle.
  Future<void> wait(
    WidgetTester tester, [
    Duration duration = const Duration(seconds: 1),
  ]) async {
    const frame = Duration(milliseconds: 50);
    for (var waited = Duration.zero; waited < duration; waited += frame) {
      await tester.pump(frame);
    }
  }

  /// Makes the screen [size], with a status bar [top] tall and a navigation
  /// bar [bottom] tall, and a keyboard [keyboard] tall over the bottom.
  void screen(
    WidgetTester tester,
    Size size, {
    double top = 0,
    double bottom = 0,
    double keyboard = 0,
  }) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = FakeViewPadding(top: top, bottom: bottom);
    // The keyboard covers the navigation bar.
    tester.view.padding = FakeViewPadding(
      top: top,
      bottom: keyboard > 0 ? 0 : bottom,
    );
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.reset);
  }

  /// Opens a dialog titled [title], with [content] and a Done button that
  /// counts its taps in [done].
  Future<void> open(
    WidgetTester tester, {
    String title = "Things",
    List<Widget> content = const [],
    bool contentScrolls = false,
    List<int>? done,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.getTheme(isDarkMode: false),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showFormDialog<void>(
                context,
                FormDialog(
                  icon: Icons.list_rounded,
                  title: title,
                  subtitle: "What there is of them.",
                  contentScrolls: contentScrolls,
                  content: content,
                  actions: [
                    ProfileButton(label: "Done", onPressed: () => done?.add(1)),
                  ],
                ),
              ),
              child: const Text("Open"),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text("Open"));
    await wait(tester);
  }

  /// Where the dialog with [title] is on the screen.
  Rect dialog(WidgetTester tester, [String title = "Things"]) => tester.getRect(
    find.ancestor(of: find.text(title), matching: find.byType(Material)).first,
  );

  /// Whether there's a hairline along the top of the content, where it goes
  /// under the header, and along the bottom, where it goes over the
  /// buttons.
  (bool, bool) hairlines(WidgetTester tester) {
    final box = tester.widget<DecoratedBox>(
      find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.position == DecorationPosition.foreground &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).border is Border,
      ),
    );
    final border = (box.decoration as BoxDecoration).border! as Border;
    return (border.top != BorderSide.none, border.bottom != BorderSide.none);
  }

  final rows = [
    for (var row = 0; row < 30; row++)
      SizedBox(height: 60, child: Text("Row $row")),
  ];

  testWidgets("a dialog too tall for the screen keeps its header and its "
      "buttons in sight, clear of the system's bars, while what's between "
      "them scrolls", (tester) async {
    screen(tester, const Size(412, 915), top: 45, bottom: 24);
    final done = <int>[];
    await open(tester, content: rows, done: done);

    // 24 clear of the status bar and of the navigation bar.
    expect(dialog(tester).top, 45 + 24);
    expect(dialog(tester).bottom, 915 - 24 - 24);
    final title = tester.getRect(find.text("Things"));
    final button = tester.getRect(find.text("Done"));
    expect(button.bottom, lessThan(dialog(tester).bottom));
    expect(hairlines(tester), (false, true));

    final first = tester.getRect(find.text("Row 0"));
    await tester.drag(find.text("Row 2"), const Offset(0, -200));
    await wait(tester);
    expect(tester.getRect(find.text("Row 0")).top, lessThan(first.top));
    expect(tester.getRect(find.text("Things")), title);
    expect(tester.getRect(find.text("Done")), button);
    expect(hairlines(tester), (true, true));

    await tester.scrollUntilVisible(
      find.text("Row 29"),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await wait(tester);
    expect(tester.getRect(find.text("Row 29")).bottom, lessThan(button.top));
    expect(tester.getRect(find.text("Things")), title);
    expect(hairlines(tester), (true, false));
    await tester.tap(find.text("Done"));
    expect(done, [1]);
  });

  testWidgets("a dialog that fits stays in the middle of the screen, or of "
      "the room over the keyboard, whatever bars there are", (tester) async {
    screen(tester, const Size(412, 915), top: 45, bottom: 24);
    await open(tester, content: [const Text("A line")]);
    expect(dialog(tester).center.dy, 915 / 2);
    expect(hairlines(tester), (false, false));

    screen(tester, const Size(412, 915), top: 45, bottom: 24, keyboard: 300);
    await wait(tester);
    expect(dialog(tester).center.dy, (915 - 300) / 2);
  });

  testWidgets("a dialog with too little room for its content between its "
      "header and buttons scrolls as a whole, as over a keyboard on a phone "
      "turned on its side", (tester) async {
    screen(tester, const Size(915, 412), top: 24, bottom: 24, keyboard: 200);
    await open(
      tester,
      content: [
        const TextField(
          autofocus: true,
          decoration: InputDecoration(hintText: "Name"),
        ),
      ],
    );
    // The field keeps its height, and is in sight.
    final field = tester.getRect(find.byType(TextField));
    expect(field.height, greaterThan(40));
    expect(field.bottom, lessThanOrEqualTo(dialog(tester).bottom));
    expect(field.top, greaterThanOrEqualTo(dialog(tester).top));

    final title = tester.getRect(find.text("Things"));
    await tester.drag(
      find.text("What there is of them."),
      const Offset(0, -60),
    );
    await wait(tester);
    expect(tester.getRect(find.text("Things")).top, lessThan(title.top));
    expect(dialog(tester).top, 24 + 24);
    expect(dialog(tester).bottom, 412 - 200 - 24);
  });

  testWidgets("a list that scrolls by itself is cut short to fit between the "
      "header and the buttons, so all of it can be reached", (tester) async {
    screen(tester, const Size(915, 412), top: 24, bottom: 24);
    await open(
      tester,
      contentScrolls: true,
      content: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 300),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (var item = 0; item < 20; item++)
                SizedBox(height: 50, child: Text("Item $item")),
            ],
          ),
        ),
      ],
    );
    final button = tester.getRect(find.text("Done"));
    final list = tester.getRect(find.byType(ListView));
    expect(list.height, lessThan(300));
    expect(list.bottom, lessThan(button.top));

    await tester.scrollUntilVisible(
      find.text("Item 19"),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await wait(tester);
    expect(tester.getRect(find.text("Item 19")).bottom, lessThan(button.top));
    expect(tester.getRect(find.text("Done")), button);
  });
}
