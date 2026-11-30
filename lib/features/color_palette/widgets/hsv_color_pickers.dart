import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

/// Interactive pointer and keyboard surface backing the 2D Saturation/Value box
/// and Hue bar.
///
/// Mouse and stylus input respond immediately on pointer down, while touch input
/// yields quick vertical scroll flicks to ancestor scroll views and accepts
/// taps, horizontal/diagonal drags, and brief press-holds for 2D picking.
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
    this.semanticLabel,
    this.semanticValue,
    this.semanticHint,
    this.semanticIncreasedValue,
    this.semanticDecreasedValue,
    this.onIncrease,
    this.onDecrease,
    this.onKeyStep,
    this.focusNode,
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

  final String? semanticLabel;
  final String? semanticValue;
  final String? semanticHint;
  final String? semanticIncreasedValue;
  final String? semanticDecreasedValue;
  final VoidCallback? onIncrease;
  final VoidCallback? onDecrease;
  final void Function(double dx, double dy)? onKeyStep;
  final FocusNode? focusNode;

  @override
  State<InteractiveColorSurface> createState() =>
      _InteractiveColorSurfaceState();
}

class _InteractiveColorSurfaceState extends State<InteractiveColorSurface> {
  FocusNode? _ownedFocusNode;
  bool _focused = false;
  bool _dragging = false;
  bool _keyboardNudging = false;

  Size _lastVisualSize = Size.zero;
  double _lastEffectiveHitHeight = 0.0;

  FocusNode get _effectiveFocusNode {
    return widget.focusNode ?? (_ownedFocusNode ??= FocusNode());
  }

  @override
  void didUpdateWidget(covariant InteractiveColorSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode != null && _ownedFocusNode != null) {
      _ownedFocusNode!.dispose();
      _ownedFocusNode = null;
    }
  }

  @override
  void dispose() {
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  Offset _toVisualLocal(Offset localPosition) {
    if (_lastVisualSize.width <= 0 || _lastVisualSize.height <= 0) {
      return localPosition;
    }
    final double verticalOffset =
        math.max(0.0, _lastEffectiveHitHeight - _lastVisualSize.height) / 2.0;
    return Offset(
      localPosition.dx.clamp(0.0, _lastVisualSize.width),
      (localPosition.dy - verticalOffset).clamp(0.0, _lastVisualSize.height),
    );
  }

  void _handlePickStart(Offset localPosition) {
    if (_lastVisualSize.width <= 0 || _lastVisualSize.height <= 0) {
      return;
    }
    _dragging = true;
    widget.onPosition(_toVisualLocal(localPosition), _lastVisualSize, false);
  }

  void _handlePickUpdate(Offset localPosition) {
    if (_lastVisualSize.width <= 0 || _lastVisualSize.height <= 0) {
      return;
    }
    _dragging = true;
    widget.onPosition(_toVisualLocal(localPosition), _lastVisualSize, false);
  }

  void _handlePickEnd() {
    if (_dragging) {
      _dragging = false;
      widget.onCommit();
    }
  }

  void _handlePickCancel() {
    _dragging = false;
  }

  void _handleFocusChange(bool focused) {
    if (_focused != focused) {
      setState(() => _focused = focused);
    }
    if (!focused && _keyboardNudging) {
      _keyboardNudging = false;
      widget.onCommit();
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    final void Function(double dx, double dy)? onKeyStep = widget.onKeyStep;
    if (onKeyStep == null) {
      return KeyEventResult.ignored;
    }

    final LogicalKeyboardKey key = event.logicalKey;
    double dx = 0.0;
    double dy = 0.0;
    bool isStepKey = true;

    if (key == LogicalKeyboardKey.arrowLeft) {
      dx = -1.0;
    } else if (key == LogicalKeyboardKey.arrowRight) {
      dx = 1.0;
    } else if (key == LogicalKeyboardKey.arrowUp) {
      if (widget.horizontalOnly) {
        dx = 1.0;
      } else {
        dy = 1.0;
      }
    } else if (key == LogicalKeyboardKey.arrowDown) {
      if (widget.horizontalOnly) {
        dx = -1.0;
      } else {
        dy = -1.0;
      }
    } else if (key == LogicalKeyboardKey.pageUp) {
      if (widget.horizontalOnly) {
        dx = 5.0;
      } else {
        dy = 5.0;
      }
    } else if (key == LogicalKeyboardKey.pageDown) {
      if (widget.horizontalOnly) {
        dx = -5.0;
      } else {
        dy = -5.0;
      }
    } else if (widget.horizontalOnly && key == LogicalKeyboardKey.home) {
      dx = -1000.0;
    } else if (widget.horizontalOnly && key == LogicalKeyboardKey.end) {
      dx = 1000.0;
    } else {
      isStepKey = false;
    }

    if (!isStepKey) {
      return KeyEventResult.ignored;
    }

    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      final double multiplier = HardwareKeyboard.instance.isShiftPressed
          ? 5.0
          : 1.0;
      _keyboardNudging = true;
      onKeyStep(dx * multiplier, dy * multiplier);
      return KeyEventResult.handled;
    }

    if (event is KeyUpEvent) {
      if (_keyboardNudging) {
        _keyboardNudging = false;
        widget.onCommit();
      }
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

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
        _lastVisualSize = visualSize;
        _lastEffectiveHitHeight = effectiveHitHeight;

        final Widget visual = MouseRegion(
          cursor: widget.cursor,
          child: SizedBox(
            width: visualSize.width,
            height: effectiveHitHeight,
            child: Center(
              child: SizedBox(
                width: visualSize.width,
                height: visualSize.height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              widget.borderRadius,
                            ),
                            border: Border.all(
                              color: _focused
                                  ? colorScheme.primary
                                  : colorScheme.outline,
                              width: _focused ? 2.0 : 1.0,
                            ),
                            boxShadow: _focused
                                ? <BoxShadow>[
                                    BoxShadow(
                                      color: colorScheme.primary.withValues(
                                        alpha: 0.32,
                                      ),
                                      blurRadius: 4,
                                      spreadRadius: 1.5,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.all(1.0),
                        child: RepaintBoundary(
                          child: CustomPaint(
                            size: Size(
                              math.max(0.0, visualSize.width - 2.0),
                              math.max(0.0, visualSize.height - 2.0),
                            ),
                            painter: widget.painter,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final Widget interactive = RawGestureDetector(
          key: widget.surfaceKey,
          behavior: HitTestBehavior.opaque,
          gestures: <Type, GestureRecognizerFactory>{
            _AdaptiveColorSurfaceGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  _AdaptiveColorSurfaceGestureRecognizer
                >(
                  () => _AdaptiveColorSurfaceGestureRecognizer(
                    horizontalOnly: widget.horizontalOnly,
                  ),
                  (_AdaptiveColorSurfaceGestureRecognizer instance) {
                    instance
                      ..horizontalOnly = widget.horizontalOnly
                      ..onPickStart = _handlePickStart
                      ..onPickUpdate = _handlePickUpdate
                      ..onPickEnd = _handlePickEnd
                      ..onPickCancel = _handlePickCancel;
                  },
                ),
          },
          child: visual,
        );

        return Semantics(
          slider: widget.semanticLabel != null,
          label: widget.semanticLabel,
          value: widget.semanticValue,
          hint: widget.semanticHint,
          increasedValue: widget.semanticIncreasedValue,
          decreasedValue: widget.semanticDecreasedValue,
          onIncrease: widget.onIncrease,
          onDecrease: widget.onDecrease,
          child: Focus(
            focusNode: _effectiveFocusNode,
            onFocusChange: _handleFocusChange,
            onKeyEvent: _handleKeyEvent,
            child: interactive,
          ),
        );
      },
    );
  }
}

class _AdaptiveColorSurfaceGestureRecognizer
    extends OneSequenceGestureRecognizer {
  _AdaptiveColorSurfaceGestureRecognizer({required this.horizontalOnly});

  bool horizontalOnly;
  ValueChanged<Offset>? onPickStart;
  ValueChanged<Offset>? onPickUpdate;
  VoidCallback? onPickEnd;
  VoidCallback? onPickCancel;

  int? _activePointer;
  Offset? _downGlobal;
  Offset? _lastLocal;
  bool _accepted = false;
  bool _resolved = false;
  Timer? _holdTimer;

  static const Duration _touchHoldAcceptDelay = Duration(milliseconds: 140);

  @override
  String get debugDescription => 'adaptive_color_surface';

  @override
  bool isPointerAllowed(PointerDownEvent event) {
    if (_activePointer != null) {
      return false;
    }
    return super.isPointerAllowed(event);
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _activePointer = event.pointer;
    _downGlobal = event.position;
    _lastLocal = event.localPosition;
    _accepted = false;
    _resolved = false;

    if (event.kind != PointerDeviceKind.touch) {
      _resolved = true;
      _accepted = true;
      resolve(GestureDisposition.accepted);
      onPickStart?.call(event.localPosition);
      return;
    }

    _holdTimer?.cancel();
    _holdTimer = Timer(_touchHoldAcceptDelay, _acceptOnTouchHold);
  }

  void _acceptOnTouchHold() {
    _holdTimer = null;
    if (_activePointer == null || _resolved) {
      return;
    }
    _resolved = true;
    _accepted = true;
    resolve(GestureDisposition.accepted);
    final Offset? local = _lastLocal;
    if (local != null) {
      onPickStart?.call(local);
    }
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _activePointer) {
      return;
    }

    if (event is PointerMoveEvent) {
      _lastLocal = event.localPosition;
      if (_accepted) {
        onPickUpdate?.call(event.localPosition);
        return;
      }
      if (_resolved || _downGlobal == null) {
        return;
      }

      final Offset delta = event.position - _downGlobal!;
      final double slopThreshold = math.min(
        12.0,
        computeHitSlop(event.kind, gestureSettings) * 0.75,
      );
      if (delta.distance < slopThreshold) {
        return;
      }

      _holdTimer?.cancel();
      _holdTimer = null;
      _resolved = true;

      final double absDx = delta.dx.abs();
      final double absDy = delta.dy.abs();
      final bool isVerticalScrollFlick = horizontalOnly
          ? absDy > absDx * 1.15
          : absDy > absDx * 1.25;

      if (isVerticalScrollFlick) {
        resolve(GestureDisposition.rejected);
        stopTrackingPointer(event.pointer);
        _resetTracking();
      } else {
        _accepted = true;
        resolve(GestureDisposition.accepted);
        onPickStart?.call(event.localPosition);
      }
      return;
    }

    if (event is PointerUpEvent) {
      _holdTimer?.cancel();
      _holdTimer = null;
      if (_accepted) {
        onPickUpdate?.call(event.localPosition);
        onPickEnd?.call();
      } else if (!_resolved) {
        _resolved = true;
        _accepted = true;
        resolve(GestureDisposition.accepted);
        onPickStart?.call(event.localPosition);
        onPickEnd?.call();
      }
      stopTrackingIfPointerNoLongerDown(event);
      return;
    }

    if (event is PointerCancelEvent) {
      _holdTimer?.cancel();
      _holdTimer = null;
      if (_accepted) {
        onPickCancel?.call();
      }
      stopTrackingIfPointerNoLongerDown(event);
    }
  }

  @override
  void acceptGesture(int pointer) {
    if (pointer == _activePointer && !_accepted) {
      _holdTimer?.cancel();
      _holdTimer = null;
      _resolved = true;
      _accepted = true;
      final Offset? local = _lastLocal;
      if (local != null) {
        onPickStart?.call(local);
      }
    }
  }

  @override
  void rejectGesture(int pointer) {
    if (pointer == _activePointer) {
      _holdTimer?.cancel();
      _holdTimer = null;
      if (_accepted) {
        onPickCancel?.call();
      }
      stopTrackingPointer(pointer);
      _resetTracking();
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _holdTimer?.cancel();
    _holdTimer = null;
    _resetTracking();
  }

  void _resetTracking() {
    _activePointer = null;
    _downGlobal = null;
    _lastLocal = null;
    _accepted = false;
    _resolved = false;
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _holdTimer = null;
    super.dispose();
  }
}

/// Renders the 2D HSV Saturation (X) vs Value (Y) gradient and selection thumb.
class SvBoxPainter extends CustomPainter {
  const SvBoxPainter({required this.hsv, this.borderRadius = 7.0});

  final HSVColor hsv;
  final double borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }
    final Rect rect = Offset.zero & size;
    final Color hueColor = HSVColor.fromAHSV(1.0, hsv.hue, 1.0, 1.0).toColor();

    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(borderRadius)),
    );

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
    canvas.restore();

    final Offset thumb = Offset(
      (hsv.saturation.clamp(0.0, 1.0)) * size.width,
      (1.0 - hsv.value.clamp(0.0, 1.0)) * size.height,
    );
    final Paint outerRing = Paint()
      ..color = Colors.black.withValues(alpha: 0.78)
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
    return oldDelegate.hsv != hsv || oldDelegate.borderRadius != borderRadius;
  }
}

/// Renders the 0–360° HSV Hue spectrum bar and active thumb.
class HueSliderPainter extends CustomPainter {
  const HueSliderPainter({required this.hue, this.borderRadius = 9.0});

  final double hue;
  final double borderRadius;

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

    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(borderRadius)),
    );
    final Paint trackPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: _hueStops,
      ).createShader(rect);
    canvas.drawRect(rect, trackPaint);
    canvas.restore();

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
    return (oldDelegate.hue - hue).abs() > 1e-4 ||
        oldDelegate.borderRadius != borderRadius;
  }
}
