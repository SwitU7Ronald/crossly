import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../repositories/chart_canvas_repository.dart';

/// Interactive horizontal and vertical scrollbars overlaid on the chart canvas.
class CanvasScrollbars extends StatelessWidget {
  const CanvasScrollbars({
    super.key,
    required this.repository,
    required this.viewportSize,
  });

  final ChartCanvasRepository repository;
  final Size viewportSize;

  static const double _barThickness = 12.0;
  static const double _barMargin = 4.0;
  static const double _minThumbLength = 28.0;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        repository,
        repository.viewportNotifier,
      ]),
      builder: (BuildContext context, _) {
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
              (showVertical ? _barThickness + _barMargin : 0.0),
        );
        final double vTrackLength = math.max(
          0.0,
          viewportSize.height -
              _barMargin * 2 -
              (showHorizontal ? _barThickness + _barMargin : 0.0),
        );

        return Stack(
          children: <Widget>[
            if (showHorizontal && hTrackLength > _minThumbLength)
              Positioned(
                left: _barMargin,
                bottom: _barMargin,
                width: hTrackLength,
                height: _barThickness,
                child: _buildBar(
                  axis: Axis.horizontal,
                  trackLength: hTrackLength,
                  viewportSpan: viewportSize.width,
                  contentStart: pan.dx,
                  contentSpan: gridWidth,
                  colorScheme: colorScheme,
                  onPanDelta: (double delta) {
                    final double minDx = math.min(
                      0.0,
                      viewportSize.width - gridWidth,
                    );
                    final double maxDx = math.max(
                      0.0,
                      viewportSize.width - gridWidth,
                    );
                    repository.setPanOffset(
                      Offset((pan.dx + delta).clamp(minDx, maxDx), pan.dy),
                    );
                  },
                ),
              ),
            if (showVertical && vTrackLength > _minThumbLength)
              Positioned(
                top: _barMargin,
                right: _barMargin,
                width: _barThickness,
                height: vTrackLength,
                child: _buildBar(
                  axis: Axis.vertical,
                  trackLength: vTrackLength,
                  viewportSpan: viewportSize.height,
                  contentStart: pan.dy,
                  contentSpan: gridHeight,
                  colorScheme: colorScheme,
                  onPanDelta: (double delta) {
                    final double minDy = math.min(
                      0.0,
                      viewportSize.height - gridHeight,
                    );
                    final double maxDy = math.max(
                      0.0,
                      viewportSize.height - gridHeight,
                    );
                    repository.setPanOffset(
                      Offset(pan.dx, (pan.dy + delta).clamp(minDy, maxDy)),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildBar({
    required Axis axis,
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
          borderRadius: BorderRadius.circular(_barThickness / 2),
          border: Border.all(
            color: colorScheme.outline.withValues(alpha: 0.35),
          ),
        ),
        child: Stack(
          children: <Widget>[
            Positioned(
              left: axis == Axis.horizontal ? thumbOffset : 2.0,
              top: axis == Axis.vertical ? thumbOffset : 2.0,
              width: axis == Axis.horizontal
                  ? thumbLength
                  : _barThickness - 4.0,
              height: axis == Axis.vertical ? thumbLength : _barThickness - 4.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(
                    (_barThickness - 4.0) / 2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
