import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

/// Interactive pointer surface backing the 2D Saturation/Value box and Hue bar.
/// Uses dedicated gesture recognizers so touch drags inside the color picker
/// never get hijacked by ancestor vertical scroll views.
class InteractiveColorSurface extends StatefulWidget {
  const InteractiveColorSurface({
    super.key,
    required this.surfaceKey,
    required this.height,
    this.hitHeight,
    this.horizontalOnly = false,
    required this.borderRadius,
    required this.cursor,
    required this.painter,
    required this.onPosition,
    required this.onCommit,
  });

  final Key surfaceKey;
  final double height;
  final double? hitHeight;
  final bool horizontalOnly;
  final double borderRadius;
  final MouseCursor cursor;
  final CustomPainter painter;
  final void Function(Offset localPosition, Size size, bool commit) onPosition;
  final VoidCallback onCommit;

  @override
  State<InteractiveColorSurface> createState() =>
      _InteractiveColorSurfaceState();
}

class _InteractiveColorSurfaceState extends State<InteractiveColorSurface> {
  bool _dragging = false;

  void _finishDrag() {
    if (_dragging) {
      _dragging = false;
      widget.onCommit();
    }
  }

  void _updateAt(Offset localPosition, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }
    _dragging = true;
    widget.onPosition(localPosition, size, false);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (!constraints.maxWidth.isFinite || constraints.maxWidth <= 0) {
          return const SizedBox.shrink();
        }
        final Size visualSize = Size(constraints.maxWidth, widget.height);
        final double effectiveHitHeight = math.max(
          widget.height,
          widget.hitHeight ?? widget.height,
        );
        final double innerRadius = math.max(0.0, widget.borderRadius - 1);

        final Widget visual = MouseRegion(
          cursor: widget.cursor,
          child: SizedBox(
            width: visualSize.width,
            height: effectiveHitHeight,
            child: Center(
              child: Container(
                width: visualSize.width,
                height: visualSize.height,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.borderRadius),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(innerRadius),
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: visualSize,
                      painter: widget.painter,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        if (widget.horizontalOnly) {
          return GestureDetector(
            key: widget.surfaceKey,
            behavior: HitTestBehavior.opaque,
            onHorizontalDragDown: (DragDownDetails details) =>
                _updateAt(details.localPosition, visualSize),
            onHorizontalDragUpdate: (DragUpdateDetails details) =>
                _updateAt(details.localPosition, visualSize),
            onHorizontalDragEnd: (_) => _finishDrag(),
            onHorizontalDragCancel: _finishDrag,
            onTapUp: (TapUpDetails details) {
              _updateAt(details.localPosition, visualSize);
              _finishDrag();
            },
            child: visual,
          );
        }

        return RawGestureDetector(
          key: widget.surfaceKey,
          behavior: HitTestBehavior.opaque,
          gestures: <Type, GestureRecognizerFactory>{
            _EagerPanGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  _EagerPanGestureRecognizer
                >(() => _EagerPanGestureRecognizer(), (
                  _EagerPanGestureRecognizer instance,
                ) {
                  instance
                    ..onDown = (DragDownDetails details) {
                      _updateAt(details.localPosition, visualSize);
                    }
                    ..onUpdate = (DragUpdateDetails details) {
                      _updateAt(details.localPosition, visualSize);
                    }
                    ..onEnd = (_) {
                      _finishDrag();
                    }
                    ..onCancel = _finishDrag;
                }),
          },
          child: visual,
        );
      },
    );
  }
}

class _EagerPanGestureRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

/// Renders the 2D HSV Saturation (X) vs Value (Y) gradient and selection thumb.
class SvBoxPainter extends CustomPainter {
  const SvBoxPainter({required this.hsv});

  final HSVColor hsv;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Color hueColor = HSVColor.fromAHSV(1.0, hsv.hue, 1.0, 1.0).toColor();

    final Paint satPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[Colors.white, hueColor],
      ).createShader(rect);
    canvas.drawRect(rect, satPaint);

    final Paint valPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Colors.transparent, Colors.black],
      ).createShader(rect);
    canvas.drawRect(rect, valPaint);

    final Offset thumb = Offset(
      (hsv.saturation.clamp(0.0, 1.0)) * size.width,
      (1.0 - hsv.value.clamp(0.0, 1.0)) * size.height,
    );
    final Paint outerRing = Paint()
      ..color = Colors.black.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final Paint innerRing = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(thumb, 7.0, outerRing);
    canvas.drawCircle(thumb, 5.2, innerRing);
  }

  @override
  bool shouldRepaint(covariant SvBoxPainter oldDelegate) {
    return oldDelegate.hsv != hsv;
  }
}

/// Renders the 0–360° HSV Hue spectrum bar and active thumb.
class HueSliderPainter extends CustomPainter {
  const HueSliderPainter({required this.hue});

  final double hue;

  static const List<Color> _hueStops = <Color>[
    Color(0xFFFF0000),
    Color(0xFFFFFF00),
    Color(0xFF00FF00),
    Color(0xFF00FFFF),
    Color(0xFF0000FF),
    Color(0xFFFF00FF),
    Color(0xFFFF0000),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }
    final Rect rect = Offset.zero & size;
    final Paint trackPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: _hueStops,
      ).createShader(rect);
    canvas.drawRect(rect, trackPaint);

    final double minX = math.min(6.0, size.width / 2);
    final double maxX = math.max(minX, size.width - 6.0);
    final double thumbX = ((hue / 360.0).clamp(0.0, 1.0)) * size.width;
    final Offset center = Offset(thumbX.clamp(minX, maxX), size.height / 2);

    final Paint fillPaint = Paint()..color = Colors.white;
    final Paint strokePaint = Paint()
      ..color = AppTheme.gridOuterBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(center, 6.5, fillPaint);
    canvas.drawCircle(center, 6.5, strokePaint);
  }

  @override
  bool shouldRepaint(covariant HueSliderPainter oldDelegate) {
    return (oldDelegate.hue - hue).abs() > 1e-4;
  }
}
