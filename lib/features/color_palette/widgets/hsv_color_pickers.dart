import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

/// Interactive pointer surface backing the 2D Saturation/Value box and Hue bar.
class InteractiveColorSurface extends StatefulWidget {
  const InteractiveColorSurface({
    super.key,
    required this.surfaceKey,
    required this.height,
    required this.borderRadius,
    required this.cursor,
    required this.painter,
    required this.onPosition,
    required this.onCommit,
  });

  final Key surfaceKey;
  final double height;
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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size size = Size(constraints.maxWidth, widget.height);
        return GestureDetector(
          key: widget.surfaceKey,
          onPanDown: (DragDownDetails details) {
            if (size.width <= 0 || size.height <= 0) {
              return;
            }
            _dragging = true;
            widget.onPosition(details.localPosition, size, false);
          },
          onPanUpdate: (DragUpdateDetails details) {
            if (size.width <= 0 || size.height <= 0) {
              return;
            }
            widget.onPosition(details.localPosition, size, false);
          },
          onPanEnd: (_) => _finishDrag(),
          onPanCancel: _finishDrag,
          child: MouseRegion(
            cursor: widget.cursor,
            child: Container(
              width: size.width,
              height: size.height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.borderRadius),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(widget.borderRadius - 1),
                child: RepaintBoundary(
                  child: CustomPaint(size: size, painter: widget.painter),
                ),
              ),
            ),
          ),
        );
      },
    );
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
    final Rect rect = Offset.zero & size;
    final Paint trackPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: _hueStops,
      ).createShader(rect);
    canvas.drawRect(rect, trackPaint);

    final double thumbX = ((hue / 360.0).clamp(0.0, 1.0)) * size.width;
    final Offset center = Offset(
      thumbX.clamp(6.0, size.width - 6.0),
      size.height / 2,
    );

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
