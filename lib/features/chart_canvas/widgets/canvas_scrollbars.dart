import 'dart:math' as math;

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

  @override
  Widget build(BuildContext context) {
    final ChartCanvasRepository repository = widget.repository;
    final Size viewportSize = widget.viewportSize;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final double barThickness = viewportSize.width < 680 ? 8.0 : 11.0;

    final double cellSize = repository.cellPixelSize;
    final double gridWidth = repository.columns * cellSize;
    final double gridHeight = repository.rows * cellSize;
    final Offset pan = repository.panOffset;

    final bool showHorizontal =
        gridWidth > viewportSize.width ||
        pan.dx < 0 ||
        pan.dx + gridWidth > viewportSize.width;
    final bool showVertical =
        gridHeight > viewportSize.height ||
        pan.dy < 0 ||
        pan.dy + gridHeight > viewportSize.height;

    if (!showHorizontal && !showVertical) {
      return const SizedBox.shrink();
    }

    final double hTrackLength = math.max(
      0.0,
      viewportSize.width -
          _barMargin * 2 -
          (showVertical ? barThickness + _barMargin : 0.0),
    );
    final double vTrackLength = math.max(
      0.0,
      viewportSize.height -
          _barMargin * 2 -
          (showHorizontal ? barThickness + _barMargin : 0.0),
    );

    return Stack(
      children: <Widget>[
        if (showHorizontal && hTrackLength > _minThumbLength)
          Positioned(
            left: _barMargin,
            bottom: _barMargin,
            width: hTrackLength,
            height: barThickness,
            child: _buildBar(
              axis: Axis.horizontal,
              barThickness: barThickness,
              trackLength: hTrackLength,
              viewportSpan: viewportSize.width,
              contentStart: pan.dx,
              contentSpan: gridWidth,
              colorScheme: colorScheme,
              onPanDelta: (double delta) {
                final Offset currentPan = repository.panOffset;
                final double minDx = math.min(
                  0.0,
                  viewportSize.width - gridWidth,
                );
                final double maxDx = math.max(
                  0.0,
                  viewportSize.width - gridWidth,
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
            top: _barMargin,
            right: _barMargin,
            width: barThickness,
            height: vTrackLength,
            child: _buildBar(
              axis: Axis.vertical,
              barThickness: barThickness,
              trackLength: vTrackLength,
              viewportSpan: viewportSize.height,
              contentStart: pan.dy,
              contentSpan: gridHeight,
              colorScheme: colorScheme,
              onPanDelta: (double delta) {
                final Offset currentPan = repository.panOffset;
                final double minDy = math.min(
                  0.0,
                  viewportSize.height - gridHeight,
                );
                final double maxDy = math.max(
                  0.0,
                  viewportSize.height - gridHeight,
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
    required double barThickness,
    required double trackLength,
    required double viewportSpan,
    required double contentStart,
    required double contentSpan,
    required ColorScheme colorScheme,
    required ValueChanged<double> onPanDelta,
  }) {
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
    final double thumbInset = barThickness <= 8.0 ? 1.5 : 2.0;
    final double thumbThickness = math.max(2.0, barThickness - thumbInset * 2);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: axis == Axis.horizontal
          ? (DragUpdateDetails details) {
              if (maxThumbTravel <= 0 || maxScroll <= 0) {
                return;
              }
              onPanDelta(-(details.delta.dx / maxThumbTravel) * maxScroll);
            }
          : null,
      onVerticalDragUpdate: axis == Axis.vertical
          ? (DragUpdateDetails details) {
              if (maxThumbTravel <= 0 || maxScroll <= 0) {
                return;
              }
              onPanDelta(-(details.delta.dy / maxThumbTravel) * maxScroll);
            }
          : null,
      onTapDown: (TapDownDetails details) {
        if (maxThumbTravel <= 0 || maxScroll <= 0) {
          return;
        }
        final double tapPos = axis == Axis.horizontal
            ? details.localPosition.dx
            : details.localPosition.dy;
        final double targetThumbOffset = (tapPos - thumbLength / 2).clamp(
          0.0,
          maxThumbTravel,
        );
        final double deltaThumb = targetThumbOffset - thumbOffset;
        onPanDelta(-(deltaThumb / maxThumbTravel) * maxScroll);
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(barThickness / 2),
          border: Border.all(
            color: colorScheme.outline.withValues(alpha: 0.35),
          ),
        ),
        child: Stack(
          children: <Widget>[
            Positioned(
              left: axis == Axis.horizontal ? thumbOffset : thumbInset,
              top: axis == Axis.vertical ? thumbOffset : thumbInset,
              width: axis == Axis.horizontal ? thumbLength : thumbThickness,
              height: axis == Axis.vertical ? thumbLength : thumbThickness,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(thumbThickness / 2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
