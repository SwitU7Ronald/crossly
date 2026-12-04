import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../repositories/chart_canvas_repository.dart';

/// Interactive horizontal and vertical scrollbars overlaid on the chart canvas.
class CanvasScrollbars extends StatefulWidget {
  const CanvasScrollbars({
    super.key,
    required this.repository,
    required this.viewportSize,
  });

  final ChartCanvasRepository repository;
  final Size viewportSize;

  @override
  State<CanvasScrollbars> createState() => _CanvasScrollbarsState();
}

class _CanvasScrollbarsState extends State<CanvasScrollbars> {
  static const double _barMargin = 4.0;
  static const double _minThumbLength = 28.0;

  late int _lastRows;
  late int _lastColumns;
  late double _lastCellSize;
  late Offset _lastPan;

  Axis? _hoveredAxis;
  Axis? _activeAxis;
  bool _preferTouchHitZone = false;

  @override
  void initState() {
    super.initState();
    _snapshotGeometry();
    _attachListeners(widget.repository);
  }

  @override
  void didUpdateWidget(covariant CanvasScrollbars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.repository != oldWidget.repository) {
      _detachListeners(oldWidget.repository);
      _attachListeners(widget.repository);
      _snapshotGeometry();
    }
  }

  @override
  void dispose() {
    _detachListeners(widget.repository);
    super.dispose();
  }

  void _attachListeners(ChartCanvasRepository repo) {
    repo.addListener(_handleGeometryChanged);
    repo.viewportNotifier.addListener(_handleGeometryChanged);
  }

  void _detachListeners(ChartCanvasRepository repo) {
    repo.removeListener(_handleGeometryChanged);
    repo.viewportNotifier.removeListener(_handleGeometryChanged);
  }

  void _snapshotGeometry() {
    final ChartCanvasRepository repo = widget.repository;
    _lastRows = repo.rows;
    _lastColumns = repo.columns;
    _lastCellSize = repo.cellPixelSize;
    _lastPan = repo.panOffset;
  }

  void _handleGeometryChanged() {
    final ChartCanvasRepository repo = widget.repository;
    if (repo.rows == _lastRows &&
        repo.columns == _lastColumns &&
        repo.cellPixelSize == _lastCellSize &&
        repo.panOffset == _lastPan) {
      return;
    }
    _snapshotGeometry();
    if (mounted) {
      setState(() {});
    }
  }

  double _resolveHitThickness(double viewportWidth) {
    if (_preferTouchHitZone || viewportWidth < 680.0) {
      return 40.0;
    }
    if (viewportWidth < 1024.0) {
      return 34.0;
    }
    return 26.0;
  }

  @override
  Widget build(BuildContext context) {
    final ChartCanvasRepository repository = widget.repository;
    final Size viewportSize = widget.viewportSize;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final double baseBarThickness = viewportSize.width < 680 ? 8.0 : 10.5;
    final double hitThickness = _resolveHitThickness(viewportSize.width);

    final double cellSize = repository.cellPixelSize;
    final double gridWidth = repository.columns * cellSize;
    final double gridHeight = repository.rows * cellSize;
    final Offset pan = repository.panOffset;
    final double leftGuard = repository.showLayoutNumbers
        ? ChartCanvasRepository.leftRulerWidthForRows(
            repository.rows,
            textScale: repository.rulerTextScale,
          )
        : 0.0;
    final double topGuard = repository.showLayoutNumbers
        ? ChartCanvasRepository.topRulerHeight(
            textScale: repository.rulerTextScale,
          )
        : 0.0;
    final double rightGuard = leftGuard;
    final double bottomGuard = topGuard;

    final ({
      bool showHorizontal,
      bool showVertical,
      double bottomReserve,
      double rightReserve,
    })
    sb = ChartCanvasRepository.scrollbarVisibility(
      repository: repository,
      viewportSize: viewportSize,
    );
    final bool showHorizontal = sb.showHorizontal;
    final bool showVertical = sb.showVertical;

    if (!showHorizontal && !showVertical) {
      return const SizedBox.shrink();
    }

    final double hHitLength = math.max(
      0.0,
      viewportSize.width - (showVertical ? hitThickness : 0.0),
    );
    final double vHitLength = math.max(
      0.0,
      viewportSize.height - (showHorizontal ? hitThickness : 0.0),
    );
    final double hTrackLength = math.max(0.0, hHitLength - _barMargin * 2);
    final double vTrackLength = math.max(0.0, vHitLength - _barMargin * 2);

    return Stack(
      children: <Widget>[
        if (showHorizontal && hTrackLength > _minThumbLength)
          Positioned(
            left: 0,
            bottom: 0,
            width: hHitLength,
            height: math.min(hitThickness, viewportSize.height),
            child: _buildBar(
              axis: Axis.horizontal,
              baseBarThickness: baseBarThickness,
              trackLength: hTrackLength,
              viewportSpan: viewportSize.width,
              contentStart: pan.dx,
              contentSpan: gridWidth,
              colorScheme: colorScheme,
              onPanDelta: (double delta) {
                final Offset currentPan = repository.panOffset;
                final double minDx = math.min(
                  0.0,
                  viewportSize.width - gridWidth - rightGuard - 24.0,
                );
                final double maxDx = math.max(
                  leftGuard + (repository.showLayoutNumbers ? 8.0 : 0.0),
                  viewportSize.width - gridWidth - rightGuard,
                );
                repository.setPanOffset(
                  Offset(
                    (currentPan.dx + delta).clamp(minDx, maxDx),
                    currentPan.dy,
                  ),
                );
              },
            ),
          ),
        if (showVertical && vTrackLength > _minThumbLength)
          Positioned(
            top: 0,
            right: 0,
            width: math.min(hitThickness, viewportSize.width),
            height: vHitLength,
            child: _buildBar(
              axis: Axis.vertical,
              baseBarThickness: baseBarThickness,
              trackLength: vTrackLength,
              viewportSpan: viewportSize.height,
              contentStart: pan.dy,
              contentSpan: gridHeight,
              colorScheme: colorScheme,
              onPanDelta: (double delta) {
                final Offset currentPan = repository.panOffset;
                final double minDy = math.min(
                  0.0,
                  viewportSize.height - gridHeight - bottomGuard - 24.0,
                );
                final double maxDy = math.max(
                  topGuard + (repository.showLayoutNumbers ? 8.0 : 0.0),
                  viewportSize.height - gridHeight - bottomGuard,
                );
                repository.setPanOffset(
                  Offset(
                    currentPan.dx,
                    (currentPan.dy + delta).clamp(minDy, maxDy),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildBar({
    required Axis axis,
    required double baseBarThickness,
    required double trackLength,
    required double viewportSpan,
    required double contentStart,
    required double contentSpan,
    required ColorScheme colorScheme,
    required ValueChanged<double> onPanDelta,
  }) {
    final bool isHovered = _hoveredAxis == axis;
    final bool isActive = _activeAxis == axis;
    final double barThickness = (isHovered || isActive)
        ? baseBarThickness + 1.5
        : baseBarThickness;

    final double totalStart = math.min(0.0, contentStart);
    final double totalEnd = math.max(viewportSpan, contentStart + contentSpan);
    final double totalSpan = math.max(viewportSpan, totalEnd - totalStart);
    final double maxScroll = math.max(0.0, totalSpan - viewportSpan);

    final double thumbLength = (trackLength * (viewportSpan / totalSpan)).clamp(
      _minThumbLength,
      trackLength,
    );
    final double maxThumbTravel = math.max(0.0, trackLength - thumbLength);
    final double scrollFraction = maxScroll > 0
        ? (-totalStart / maxScroll).clamp(0.0, 1.0)
        : 0.0;
    final double thumbOffset = scrollFraction * maxThumbTravel;
    final double thumbInset = barThickness <= 8.5 ? 1.5 : 2.0;
    final double thumbThickness = math.max(2.0, barThickness - thumbInset * 2);

    final Color trackFill = isActive
        ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.94)
        : (isHovered
              ? colorScheme.surfaceContainerHigh.withValues(alpha: 0.90)
              : colorScheme.surfaceContainerHigh.withValues(alpha: 0.72));
    final Color trackBorder = isActive
        ? colorScheme.primary.withValues(alpha: 0.65)
        : (isHovered
              ? colorScheme.outline.withValues(alpha: 0.85)
              : colorScheme.outline.withValues(alpha: 0.35));
    final Color thumbColor = isActive
        ? colorScheme.primary
        : (isHovered
              ? colorScheme.onSurfaceVariant.withValues(alpha: 0.85)
              : colorScheme.onSurfaceVariant.withValues(alpha: 0.55));

    void setActive(Axis? next) {
      if (_activeAxis == next) {
        return;
      }
      setState(() => _activeAxis = next);
    }

    return MouseRegion(
      opaque: true,
      cursor: isActive ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
      onEnter: (_) {
        widget.repository.setHoveredCell(null);
        if (_hoveredAxis != axis) {
          setState(() => _hoveredAxis = axis);
        }
      },
      onHover: (_) {
        widget.repository.setHoveredCell(null);
      },
      onExit: (_) {
        if (_hoveredAxis == axis) {
          setState(() => _hoveredAxis = null);
        }
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (PointerDownEvent event) {
          if (event.kind == PointerDeviceKind.touch && !_preferTouchHitZone) {
            setState(() => _preferTouchHitZone = true);
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: axis == Axis.horizontal
              ? (_) => setActive(Axis.horizontal)
              : null,
          onHorizontalDragUpdate: axis == Axis.horizontal
              ? (DragUpdateDetails details) {
                  if (maxThumbTravel <= 0 || maxScroll <= 0) {
                    return;
                  }
                  onPanDelta(-(details.delta.dx / maxThumbTravel) * maxScroll);
                }
              : null,
          onHorizontalDragEnd: axis == Axis.horizontal
              ? (_) => setActive(null)
              : null,
          onHorizontalDragCancel: axis == Axis.horizontal
              ? () => setActive(null)
              : null,
          onVerticalDragStart: axis == Axis.vertical
              ? (_) => setActive(Axis.vertical)
              : null,
          onVerticalDragUpdate: axis == Axis.vertical
              ? (DragUpdateDetails details) {
                  if (maxThumbTravel <= 0 || maxScroll <= 0) {
                    return;
                  }
                  onPanDelta(-(details.delta.dy / maxThumbTravel) * maxScroll);
                }
              : null,
          onVerticalDragEnd: axis == Axis.vertical
              ? (_) => setActive(null)
              : null,
          onVerticalDragCancel: axis == Axis.vertical
              ? () => setActive(null)
              : null,
          onTapDown: (TapDownDetails details) {
            setActive(axis);
            if (maxThumbTravel <= 0 || maxScroll <= 0) {
              return;
            }
            final double rawPos = axis == Axis.horizontal
                ? details.localPosition.dx
                : details.localPosition.dy;
            final double tapPos = rawPos - _barMargin;
            final double targetThumbOffset = (tapPos - thumbLength / 2).clamp(
              0.0,
              maxThumbTravel,
            );
            final double deltaThumb = targetThumbOffset - thumbOffset;
            onPanDelta(-(deltaThumb / maxThumbTravel) * maxScroll);
          },
          onTapUp: (_) => setActive(null),
          onTapCancel: () => setActive(null),
          child: Align(
            alignment: axis == Axis.horizontal
                ? Alignment.bottomCenter
                : Alignment.centerRight,
            child: Padding(
              padding: axis == Axis.horizontal
                  ? const EdgeInsets.fromLTRB(
                      _barMargin,
                      0,
                      _barMargin,
                      _barMargin,
                    )
                  : const EdgeInsets.fromLTRB(
                      0,
                      _barMargin,
                      _barMargin,
                      _barMargin,
                    ),
              child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 110),
                curve: Curves.easeOut,
                width: axis == Axis.horizontal ? trackLength : barThickness,
                height: axis == Axis.vertical ? trackLength : barThickness,
                decoration: BoxDecoration(
                  color: trackFill,
                  borderRadius: BorderRadius.circular(barThickness / 2),
                  border: Border.all(color: trackBorder),
                ),
                child: Stack(
                  children: <Widget>[
                    Positioned(
                      left: axis == Axis.horizontal ? thumbOffset : thumbInset,
                      top: axis == Axis.vertical ? thumbOffset : thumbInset,
                      width: axis == Axis.horizontal
                          ? thumbLength
                          : thumbThickness,
                      height: axis == Axis.vertical
                          ? thumbLength
                          : thumbThickness,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: thumbColor,
                          borderRadius: BorderRadius.circular(
                            thumbThickness / 2,
                          ),
                        ),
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
  }
}
