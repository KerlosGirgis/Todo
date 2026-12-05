import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions/theme_extensions.dart';
import '../../core/theme/palette.dart';
import 'settings_group.dart';

/// Opens [dialog], fading and growing it into view like the profile page's
/// dialogs.
Future<T?> showFormDialog<T>(BuildContext context, Widget dialog) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, animation, secondaryAnimation) => dialog,
    transitionBuilder: formDialogTransition,
  );
}

/// How a dialog comes into view, and goes: fading in as it grows from a
/// little smaller. Also for one opened another way, such as the avatar's,
/// which needs a page route for its hero to fly into.
Widget formDialogTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  final curvedAnimation = CurvedAnimation(
    parent: animation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  return FadeTransition(
    opacity: curvedAnimation,
    child: ScaleTransition(
      scale: Tween<double>(begin: 0.95, end: 1).animate(curvedAnimation),
      child: child,
    ),
  );
}

/// Closes the dialog [context] is in, even once another page has come over
/// it: the lock page does, when the app locks again while the dialog waits
/// on another app, such as the file picker. [Navigator.pop] would close the
/// lock page instead, as it closes whichever page is on top.
void closeFormDialog(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route == null || !route.isActive) return;
  if (route.isCurrent) {
    Navigator.of(context).pop();
  } else {
    Navigator.of(context).removeRoute(route);
  }
}

/// A dialog in the style of the profile page's, under a header of its own:
/// an [icon] on a tile in the app's blues, then the [title] over a line of
/// [subtitle], and a button at the end that closes it. Then its [content],
/// if it has any, and its [actions] side by side at the bottom. The header
/// and the actions stay where they are while the content scrolls between
/// them, on a screen too short for all of it.
class FormDialog extends StatelessWidget {
  const FormDialog({
    super.key,
    required this.icon,
    this.color,
    required this.title,
    required this.subtitle,
    required this.content,
    this.contentScrolls = false,
    required this.actions,
  });

  final IconData icon;

  /// The colour of the icon's tile, such as red for a dialog that deletes,
  /// in place of the app's blues.
  final Color? color;
  final String title;
  final String subtitle;
  final List<Widget> content;

  /// Whether the [content] scrolls by itself, as a list of notes does, so
  /// it's given the room between the header and the actions, to fit in as
  /// it can, rather than scrolled.
  final bool contentScrolls;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return DialogFrame(
      header: Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Row(
          children: [
            _HeaderIcon(icon, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: context.colors.wB,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: context.colors.wB.withValues(alpha: 0.55),
                      fontSize: 13.5,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const _CloseButton(),
          ],
        ),
      ),
      childScrolls: contentScrolls,
      footer: Padding(
        // Straight under the header's gap when there's no content.
        padding: EdgeInsets.only(top: content.isEmpty ? 0 : 20),
        child: Row(
          children: [
            for (final (index, action) in actions.indexed) ...[
              if (index > 0) const SizedBox(width: 12),
              Expanded(child: action),
            ],
          ],
        ),
      ),
      child: content.isEmpty
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Each shrinks to the room it's given, when it scrolls by
                // itself.
                for (final part in content)
                  contentScrolls ? Flexible(child: part) : part,
              ],
            ),
    );
  }
}

/// What the app's dialogs are drawn on: the dialogs' colour, with large
/// round corners and the theme's hairline round them, at most [maxWidth]
/// wide and [inset] in from the sides of the screen. It sits in the middle
/// of the screen, as far as the status bar and the navigation bar, or the
/// keyboard, let it: on a screen too short for it, it stays 24 clear of
/// them. Its [header] and [footer], if it has them, stay where they are
/// while its [child] scrolls between them, unless that would leave the
/// child too little room, when the three scroll together. Without either,
/// the child scrolls as a whole. All of it is set in by [padding]. The
/// sizes are a [FormDialog]'s unless given.
class DialogFrame extends StatelessWidget {
  const DialogFrame({
    super.key,
    this.maxWidth = 440,
    this.inset = 24,
    this.padding = const EdgeInsets.all(20),
    this.clipBehavior,
    this.header,
    this.child,
    this.childScrolls = false,
    this.footer,
  });

  final double maxWidth;
  final double inset;
  final EdgeInsetsGeometry padding;

  /// How what's in it is cut to its corners, if it is.
  final Clip? clipBehavior;

  /// What stays at the top, such as the title, with the gap under it.
  final Widget? header;
  final Widget? child;

  /// Whether the [child] scrolls by itself, as a list does, so it's given
  /// the room between the [header] and [footer] rather than scrolled.
  final bool childScrolls;

  /// What stays at the bottom, such as the buttons, with the gap over them.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    // A Dialog's, but placed clear of the system's bars.
    return Semantics(
      role: SemanticsRole.dialog,
      child: AnimatedPadding(
        padding:
            MediaQuery.viewInsetsOf(context) +
            EdgeInsets.symmetric(horizontal: inset, vertical: 24),
        duration: const Duration(milliseconds: 100),
        curve: Curves.decelerate,
        child: MediaQuery.removeViewInsets(
          removeLeft: true,
          removeTop: true,
          removeRight: true,
          removeBottom: true,
          context: context,
          child: CustomSingleChildLayout(
            delegate: _DialogPlacement(MediaQuery.paddingOf(context)),
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: 280, maxWidth: maxWidth),
              child: Material(
                color: context.colors.dialogBackground,
                shape: RoundedSuperellipseBorder(
                  borderRadius: const BorderRadius.all(Radius.circular(28)),
                  side: context.colors.dialogSide,
                ),
                clipBehavior: clipBehavior ?? Clip.none,
                child: _layOut(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _layOut(BuildContext context) {
    final header = this.header;
    final child = this.child;
    final footer = this.footer;
    if (header == null && footer == null) {
      return SingleChildScrollView(padding: padding, child: child);
    }
    final edges = padding.resolve(Directionality.of(context));
    final sides = EdgeInsets.only(left: edges.left, right: edges.right);
    final childPadding = sides.copyWith(
      top: header == null ? edges.top : 0,
      bottom: footer == null ? edges.bottom : 0,
    );
    return LayoutBuilder(
      // Scrolls only once the dialog is too short for the header and footer
      // to stay where they are.
      builder: (context, constraints) => SingleChildScrollView(
        child: _FixedEnds(
          maxHeight: constraints.maxHeight,
          bodyScrolls: childScrolls,
          header: header == null
              ? null
              : Padding(
                  padding: sides.copyWith(top: edges.top),
                  child: header,
                ),
          body: child == null
              ? null
              : childScrolls
              ? Padding(padding: childPadding, child: child)
              : _ScrollingBody(
                  padding: childPadding,
                  under: header != null,
                  over: footer != null,
                  child: child,
                ),
          footer: footer == null
              ? null
              : Padding(
                  padding: sides.copyWith(bottom: edges.bottom),
                  child: footer,
                ),
        ),
      ),
    );
  }
}

/// Places a dialog in the middle of the room it has, as a [Dialog] does,
/// but clear of [bars], how far in the status bar and the navigation bar
/// come: no taller than the room between them, and moved off one it would
/// cover.
class _DialogPlacement extends SingleChildLayoutDelegate {
  const _DialogPlacement(this.bars);

  final EdgeInsets bars;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    return constraints.loosen().copyWith(
      maxHeight: math.max(0.0, constraints.maxHeight - bars.vertical),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final middle = (size.height - childSize.height) / 2;
    final lowest = size.height - bars.bottom - childSize.height;
    return Offset(
      (size.width - childSize.width) / 2,
      math.max(bars.top, math.min(middle, lowest)),
    );
  }

  @override
  bool shouldRelayout(_DialogPlacement oldDelegate) => bars != oldDelegate.bars;
}

/// The parts of a dialog whose header and footer stay where they are.
enum _Part { header, body, footer }

/// Lays out a dialog's [header], [body] and [footer] one under another, as
/// wide as the dialog, with the body given the room the others leave it of
/// [maxHeight], to scroll in. With too little room for that, it has all it
/// wants instead, unless it [bodyScrolls] itself, and then a little, and
/// all three scroll in the dialog's scroll view.
class _FixedEnds extends SlottedMultiChildRenderObjectWidget<_Part, RenderBox> {
  const _FixedEnds({
    required this.maxHeight,
    required this.bodyScrolls,
    this.header,
    this.body,
    this.footer,
  });

  /// The tallest the dialog can be.
  final double maxHeight;
  final bool bodyScrolls;
  final Widget? header;
  final Widget? body;
  final Widget? footer;

  @override
  Iterable<_Part> get slots => _Part.values;

  @override
  Widget? childForSlot(_Part slot) => switch (slot) {
    _Part.header => header,
    _Part.body => body,
    _Part.footer => footer,
  };

  @override
  _RenderFixedEnds createRenderObject(BuildContext context) =>
      _RenderFixedEnds(maxHeight: maxHeight, bodyScrolls: bodyScrolls);

  @override
  void updateRenderObject(BuildContext context, _RenderFixedEnds renderObject) {
    renderObject
      ..maxHeight = maxHeight
      ..bodyScrolls = bodyScrolls;
  }
}

class _RenderFixedEnds extends RenderBox
    with SlottedContainerRenderObjectMixin<_Part, RenderBox> {
  _RenderFixedEnds({required this._maxHeight, required this._bodyScrolls});

  /// The least room worth leaving the body between a header and a footer
  /// that stay where they are: about two rows of a form.
  static const minBodyHeight = 96.0;

  double get maxHeight => _maxHeight;
  double _maxHeight;
  set maxHeight(double value) {
    if (value == _maxHeight) return;
    _maxHeight = value;
    markNeedsLayout();
  }

  bool get bodyScrolls => _bodyScrolls;
  bool _bodyScrolls;
  set bodyScrolls(bool value) {
    if (value == _bodyScrolls) return;
    _bodyScrolls = value;
    markNeedsLayout();
  }

  /// The parts there are, top to bottom.
  Iterable<RenderBox> get _parts => _Part.values.map(childForSlot).nonNulls;

  @override
  void performLayout() {
    final across = BoxConstraints.tightFor(width: constraints.maxWidth);
    double heightOf(RenderBox? part, BoxConstraints constraints) {
      if (part == null) return 0;
      part.layout(constraints, parentUsesSize: true);
      return part.size.height;
    }

    final header = childForSlot(_Part.header);
    final body = childForSlot(_Part.body);
    final footer = childForSlot(_Part.footer);
    final headerHeight = heightOf(header, across);
    final footerHeight = heightOf(footer, across);
    final room = maxHeight - headerHeight - footerHeight;
    final bodyHeight = heightOf(
      body,
      room >= minBodyHeight
          ? across.copyWith(maxHeight: room)
          // A body that scrolls by itself needs some bound all the same.
          : bodyScrolls
          ? across.copyWith(maxHeight: minBodyHeight)
          : across,
    );
    var top = 0.0;
    for (final (part, height) in [
      (header, headerHeight),
      (body, bodyHeight),
      (footer, footerHeight),
    ]) {
      if (part != null) {
        (part.parentData! as BoxParentData).offset = Offset(0, top);
      }
      top += height;
    }
    size = constraints.constrain(Size(constraints.maxWidth, top));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final part in _parts) {
      context.paintChild(
        part,
        offset + (part.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final part in _parts) {
      final hit = result.addWithPaintOffset(
        offset: (part.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, position) => part.hitTest(result, position: position),
      );
      if (hit) return true;
    }
    return false;
  }
}

/// The part of a dialog that scrolls between a header and a footer that
/// stay where they are: its [child], set in by [padding], with a hairline
/// along the edge it goes [under] the header by, and the one it goes [over]
/// the footer by, each faded in as the content goes past it, like the
/// pages' title bars.
class _ScrollingBody extends StatefulWidget {
  const _ScrollingBody({
    required this.padding,
    required this.under,
    required this.over,
    required this.child,
  });

  final EdgeInsets padding;
  final bool under;
  final bool over;
  final Widget child;

  @override
  State<_ScrollingBody> createState() => _ScrollingBodyState();
}

class _ScrollingBodyState extends State<_ScrollingBody> {
  /// How much of the content has gone under the header and how much is
  /// still to come over the footer, each up to the 16 the hairlines take to
  /// fade in.
  double _hidden = 0;
  double _toCome = 0;

  bool _scrolled(Notification notification) {
    // Only this one's own, not a list's in it.
    final metrics = switch (notification) {
      ScrollUpdateNotification(depth: 0, :final metrics) => metrics,
      ScrollMetricsNotification(depth: 0, :final metrics) => metrics,
      _ => null,
    };
    if (metrics != null) {
      final hidden = math.min(metrics.extentBefore, 16.0);
      final toCome = math.min(metrics.extentAfter, 16.0);
      if (hidden != _hidden || toCome != _toCome) {
        setState(() {
          _hidden = hidden;
          _toCome = toCome;
        });
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.wB;
    BorderSide hairline(bool shown, double past) => shown && past > 0
        ? BorderSide(width: 0.5, color: ink.withValues(alpha: 0.16 * past / 16))
        : BorderSide.none;
    return NotificationListener<Notification>(
      onNotification: _scrolled,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(
            top: hairline(widget.under, _hidden),
            bottom: hairline(widget.over, _toCome),
          ),
        ),
        child: SingleChildScrollView(
          padding: widget.padding,
          child: widget.child,
        ),
      ),
    );
  }
}

/// The dialog's icon, white on a tile with the add button's gradient, or
/// one that lightens [color] the same way.
class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon(this.icon, {this.color});

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: const RoundedSuperellipseBorder(
          borderRadius: BorderRadius.all(Radius.circular(15)),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: color == null
              ? [
                  AppPalette.accent,
                  Color.lerp(AppPalette.accent, AppPalette.highlight, 0.7)!,
                ]
              : [color, Color.lerp(color, Colors.white, 0.25)!],
        ),
        shadows: [
          BoxShadow(
            color: (color ?? AppPalette.accent).withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SizedBox.square(
        dimension: 48,
        child: Icon(icon, size: 25, color: Colors.white),
      ),
    );
  }
}

/// A small round button that closes the dialog, as on iOS's sheets.
class _CloseButton extends StatelessWidget {
  const _CloseButton();

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.wB;
    return Tooltip(
      message: MaterialLocalizations.of(context).closeButtonTooltip,
      child: Material(
        color: ink.withValues(alpha: 0.07),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: () => Navigator.of(context).pop(),
          customBorder: const CircleBorder(),
          splashFactory: NoSplash.splashFactory,
          highlightColor: ink.withValues(alpha: 0.1),
          child: SizedBox.square(
            dimension: 30,
            child: Icon(
              Icons.close_rounded,
              size: 18,
              color: ink.withValues(alpha: 0.55),
            ),
          ),
        ),
      ),
    );
  }
}

/// The look of a [FormDialog]'s text fields: filled, with the accent around
/// the one being typed in, as on the profile page's name dialog.
InputDecoration formFieldDecoration(
  BuildContext context, {
  required String hint,
}) {
  final shape = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide.none,
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: context.colors.wB.withValues(alpha: 0.35)),
    filled: true,
    fillColor: context.colors.wB.withValues(alpha: 0.06),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: shape,
    enabledBorder: shape,
    focusedBorder: shape.copyWith(
      borderSide: const BorderSide(color: AppPalette.accent, width: 1.5),
    ),
  );
}

/// Rows of options, such as [SettingsTile]s, on one surface filled like the
/// text fields, with hairlines between them that start where their text
/// does. It eases to its new height when a row comes or goes.
class FormDialogGroup extends StatelessWidget {
  const FormDialogGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final hairline = Divider(
      height: 0.5,
      thickness: 0.5,
      indent: SettingsTile.textInset,
      color: context.colors.wB.withValues(alpha: 0.1),
    );
    return Material(
      color: context.colors.wB.withValues(alpha: 0.06),
      shape: const RoundedSuperellipseBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(
          children: [
            for (final (index, child) in children.indexed) ...[
              if (index > 0) hairline,
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// A segment of a segmented control on a [FormDialog], such as the task's
/// reminder's.
class FormSegment extends StatelessWidget {
  const FormSegment(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Text(label, style: const TextStyle(fontSize: 14.5)),
    );
  }
}
