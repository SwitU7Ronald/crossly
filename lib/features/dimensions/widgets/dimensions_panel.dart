import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/measurement_unit.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/input_formatters.dart';
import '../../../core/utils/measurement_utils.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/adaptive_scrollbar.dart';
import '../models/chart_dimensions.dart';
import '../models/chart_orientation.dart';
import '../repositories/dimensions_repository.dart';

class _DimensionFieldState {
  _DimensionFieldState({
    required this.widgetKey,
    required double initialValue,
    required MeasurementUnit initialUnit,
    required int initialMinDecimals,
    required this.onValidApply,
  }) : controller = TextEditingController(
         text: MeasurementUtils.formatLength(
           initialValue,
           initialUnit,
           minDecimals: initialMinDecimals,
         ),
       ),
       focusNode = FocusNode();

  final Key widgetKey;
  final void Function(double value) onValidApply;
  final TextEditingController controller;
  final FocusNode focusNode;
  String? errorText;

  void syncFrom(
    double targetValue,
    MeasurementUnit unit, {
    required int minDecimals,
    required bool force,
  }) {
    final double? currentParsed = MeasurementUtils.parsePositiveNumber(
      controller.text,
    );
    final bool numericDiffers =
        currentParsed == null || (currentParsed - targetValue).abs() > 1e-6;
    if (!force && !numericDiffers && focusNode.hasFocus) {
      return;
    }

    final String formatted = MeasurementUtils.formatLength(
      targetValue,
      unit,
      minDecimals: minDecimals,
    );
    if (controller.text != formatted) {
      controller.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    errorText = null;
  }

  bool normalizeIfValid(
    MeasurementUnit unit, {
    required int minDecimals,
    required String? Function(double? value, bool isEmpty) validator,
  }) {
    final String raw = controller.text;
    final bool isEmpty = raw.trim().isEmpty;
    final double? parsed = MeasurementUtils.parsePositiveNumber(raw);
    final String? validationError = validator(parsed, isEmpty);
    if (validationError != null || parsed == null) {
      final String nextError = validationError ?? errorText ?? 'Invalid value';
      final bool changed = errorText != nextError;
      errorText = nextError;
      return changed;
    }

    final String formatted = MeasurementUtils.formatLength(
      parsed,
      unit,
      minDecimals: minDecimals,
    );
    if (controller.text != formatted) {
      controller.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    final bool cleared = errorText != null;
    errorText = null;
    return cleared;
  }

  void dispose() {
    focusNode.dispose();
    controller.dispose();
  }
}

/// Inspector panel for measurement unit selection (`in` / `cm`),
/// physical chart dimensions, single box size, and orientation switching.
class DimensionsPanel extends StatefulWidget {
  const DimensionsPanel({super.key, required this.repository});

  final DimensionsRepository repository;

  @override
  State<DimensionsPanel> createState() => _DimensionsPanelState();
}

class _DimensionsPanelState extends State<DimensionsPanel> {
  late final _DimensionFieldState _widthField;
  late final _DimensionFieldState _heightField;
  late final _DimensionFieldState _boxSizeField;
  late final List<_DimensionFieldState> _fields;

  late ChartDimensions _lastSyncedDimensions;
  bool _isApplyingFieldEdit = false;

  @override
  void initState() {
    super.initState();
    final ChartDimensions dims = widget.repository.dimensions;
    _lastSyncedDimensions = dims;

    _widthField = _DimensionFieldState(
      widgetKey: const Key('dimensions_width_input'),
      initialValue: dims.width,
      initialUnit: dims.unit,
      initialMinDecimals: 1,
      onValidApply: (double v) => widget.repository.updateDimensions(width: v),
    );
    _heightField = _DimensionFieldState(
      widgetKey: const Key('dimensions_height_input'),
      initialValue: dims.height,
      initialUnit: dims.unit,
      initialMinDecimals: 1,
      onValidApply: (double v) => widget.repository.updateDimensions(height: v),
    );
    _boxSizeField = _DimensionFieldState(
      widgetKey: const Key('dimensions_box_size_input'),
      initialValue: dims.boxSize,
      initialUnit: dims.unit,
      initialMinDecimals: _boxSizeMinDecimals(dims.boxSize, dims.unit),
      onValidApply: (double v) =>
          widget.repository.updateDimensions(boxSize: v),
    );

    _fields = <_DimensionFieldState>[_widthField, _heightField, _boxSizeField];

    _widthField.focusNode.addListener(
      () => _handleFieldFocusChange(_widthField, minDecimals: 1),
    );
    _heightField.focusNode.addListener(
      () => _handleFieldFocusChange(_heightField, minDecimals: 1),
    );
    _boxSizeField.focusNode.addListener(
      () => _handleFieldFocusChange(
        _boxSizeField,
        minDecimals: _boxSizeMinDecimals(
          widget.repository.dimensions.boxSize,
          widget.repository.dimensions.unit,
        ),
      ),
    );

    widget.repository.addListener(_handleRepositoryChanged);
  }

  @override
  void didUpdateWidget(covariant DimensionsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.repository != oldWidget.repository) {
      oldWidget.repository.removeListener(_handleRepositoryChanged);
      widget.repository.addListener(_handleRepositoryChanged);
      _syncAllFields(widget.repository.dimensions, force: true);
      _lastSyncedDimensions = widget.repository.dimensions;
    }
  }

  @override
  void dispose() {
    widget.repository.removeListener(_handleRepositoryChanged);
    for (final _DimensionFieldState field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  int _boxSizeMinDecimals(double value, MeasurementUnit unit) {
    return (unit == MeasurementUnit.inches || value < 1.0) ? 2 : 1;
  }

  void _handleRepositoryChanged() {
    final ChartDimensions dims = widget.repository.dimensions;
    if (dims == _lastSyncedDimensions) {
      return;
    }

    if (!_isApplyingFieldEdit) {
      final bool unitChanged = dims.unit != _lastSyncedDimensions.unit;
      _syncAllFields(dims, force: unitChanged);
    }

    _lastSyncedDimensions = dims;
    if (mounted) {
      setState(() {});
    }
  }

  void _syncAllFields(ChartDimensions dims, {required bool force}) {
    _widthField.syncFrom(dims.width, dims.unit, minDecimals: 1, force: force);
    _heightField.syncFrom(dims.height, dims.unit, minDecimals: 1, force: force);
    _boxSizeField.syncFrom(
      dims.boxSize,
      dims.unit,
      minDecimals: _boxSizeMinDecimals(dims.boxSize, dims.unit),
      force: force,
    );
  }

  void _handleFieldFocusChange(
    _DimensionFieldState field, {
    required int minDecimals,
  }) {
    if (!field.focusNode.hasFocus &&
        field.normalizeIfValid(
          widget.repository.unit,
          minDecimals: minDecimals,
          validator: (double? parsed, bool isEmpty) =>
              _validateField(field, parsed, isEmpty: isEmpty),
        )) {
      setState(() {});
    }
  }

  String? _validateField(
    _DimensionFieldState field,
    double? parsed, {
    required bool isEmpty,
  }) {
    final ChartDimensions dims = widget.repository.dimensions;
    if (field == _widthField) {
      return MeasurementUtils.validateLength(
        parsed,
        boxSize: dims.boxSize,
        unit: dims.unit,
        label: 'Width',
        maxAxis: ChartDimensions.maxAxis,
        isEmpty: isEmpty,
      );
    }
    if (field == _heightField) {
      return MeasurementUtils.validateLength(
        parsed,
        boxSize: dims.boxSize,
        unit: dims.unit,
        label: 'Height',
        maxAxis: ChartDimensions.maxAxis,
        isEmpty: isEmpty,
      );
    }
    return MeasurementUtils.validateBoxSize(
      parsed,
      width: dims.width,
      height: dims.height,
      unit: dims.unit,
      maxAxis: ChartDimensions.maxAxis,
      isEmpty: isEmpty,
    );
  }

  void _onFieldChanged(
    _DimensionFieldState field,
    String raw,
    String invalidLabel,
  ) {
    final bool isEmpty = raw.trim().isEmpty;
    final double? parsed = MeasurementUtils.parsePositiveNumber(raw);
    final ChartDimensions dims = widget.repository.dimensions;
    final String? error = _validateField(field, parsed, isEmpty: isEmpty);

    if (error != null || parsed == null) {
      setState(() {
        field.errorText = error ?? '$invalidLabel > 0${dims.unit.suffix}';
      });
      return;
    }

    setState(() {
      field.errorText = null;
    });
    _isApplyingFieldEdit = true;
    try {
      field.onValidApply(parsed);
    } finally {
      _isApplyingFieldEdit = false;
    }
    _revalidateOtherFields(field);
  }

  void _onFieldSubmitted(
    _DimensionFieldState field, {
    required int minDecimals,
    bool unfocusOnSubmit = false,
  }) {
    if (field.normalizeIfValid(
      widget.repository.unit,
      minDecimals: minDecimals,
      validator: (double? parsed, bool isEmpty) =>
          _validateField(field, parsed, isEmpty: isEmpty),
    )) {
      setState(() {});
    }
    if (unfocusOnSubmit) {
      field.focusNode.unfocus();
      FocusScope.of(context).unfocus();
    }
  }

  void _revertInvalidFields() {
    FocusScope.of(context).unfocus();
    setState(() {
      _syncAllFields(widget.repository.dimensions, force: true);
    });
  }

  void _revalidateOtherFields(_DimensionFieldState editedField) {
    final ChartDimensions dims = widget.repository.dimensions;
    bool changed = false;

    if (editedField != _widthField && _widthField.errorText != null) {
      final double? w = MeasurementUtils.parsePositiveNumber(
        _widthField.controller.text,
      );
      final String? err = MeasurementUtils.validateLength(
        w,
        boxSize: dims.boxSize,
        unit: dims.unit,
        label: 'Width',
        maxAxis: ChartDimensions.maxAxis,
      );
      if (err != _widthField.errorText) {
        _widthField.errorText = err;
        changed = true;
      }
      _isApplyingFieldEdit = true;
      try {
        if (err == null && w != null) {
          _widthField.onValidApply(w);
        }
      } finally {
        _isApplyingFieldEdit = false;
      }
    }

    if (editedField != _heightField && _heightField.errorText != null) {
      final double? h = MeasurementUtils.parsePositiveNumber(
        _heightField.controller.text,
      );
      final String? err = MeasurementUtils.validateLength(
        h,
        boxSize: dims.boxSize,
        unit: dims.unit,
        label: 'Height',
        maxAxis: ChartDimensions.maxAxis,
      );
      if (err != _heightField.errorText) {
        _heightField.errorText = err;
        changed = true;
      }
      _isApplyingFieldEdit = true;
      try {
        if (err == null && h != null) {
          _heightField.onValidApply(h);
        }
      } finally {
        _isApplyingFieldEdit = false;
      }
    }

    if (editedField != _boxSizeField && _boxSizeField.errorText != null) {
      final double? b = MeasurementUtils.parsePositiveNumber(
        _boxSizeField.controller.text,
      );
      final String? err = MeasurementUtils.validateBoxSize(
        b,
        width: dims.width,
        height: dims.height,
        unit: dims.unit,
        maxAxis: ChartDimensions.maxAxis,
      );
      if (err != _boxSizeField.errorText) {
        _boxSizeField.errorText = err;
        changed = true;
      }
      _isApplyingFieldEdit = true;
      try {
        if (err == null && b != null) {
          _boxSizeField.onValidApply(b);
        }
      } finally {
        _isApplyingFieldEdit = false;
      }
    }

    if (changed && mounted) {
      setState(() {});
    }
  }

  void _onUnitChanged(Set<MeasurementUnit> selection) {
    if (selection.isEmpty) {
      return;
    }
    FocusScope.of(context).unfocus();
    widget.repository.setMeasurementUnit(selection.first);
  }

  void _onOrientationChanged(Set<ChartOrientation> selection) {
    if (selection.isEmpty) {
      return;
    }
    FocusScope.of(context).unfocus();
    widget.repository.setOrientation(selection.first);
  }

  ButtonStyle _segmentedButtonStyle(bool useCompactTouch) {
    if (useCompactTouch) {
      return const ButtonStyle(
        padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
          EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        ),
        minimumSize: WidgetStatePropertyAll<Size>(Size(0, 44)),
        tapTargetSize: MaterialTapTargetSize.padded,
      );
    }
    return const ButtonStyle(
      padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      ),
      minimumSize: WidgetStatePropertyAll<Size>(Size(0, 36)),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildSegmentLabel({
    required String text,
    required bool scaleDownIfTight,
    required double fontSize,
  }) {
    final Text label = Text(
      text,
      textAlign: TextAlign.center,
      maxLines: 1,
      softWrap: false,
      overflow: scaleDownIfTight ? TextOverflow.visible : TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
        height: 1.15,
      ),
    );
    if (scaleDownIfTight) {
      return FittedBox(fit: BoxFit.scaleDown, child: label);
    }
    return label;
  }

  Widget _buildUnitSelector({
    required MeasurementUnit unit,
    required double effectiveWidth,
    required bool useCompactTouch,
  }) {
    final bool compactScaleDown = effectiveWidth < 225.0;
    final double fontSize = useCompactTouch ? 12.5 : 11.5;

    return SegmentedButton<MeasurementUnit>(
      key: const Key('dimensions_unit_selector'),
      showSelectedIcon: false,
      style: _segmentedButtonStyle(useCompactTouch),
      segments: MeasurementUnit.values
          .map((MeasurementUnit u) {
            final String labelText;
            if (effectiveWidth >= 272.0) {
              labelText = u.label;
            } else if (effectiveWidth >= 225.0) {
              labelText = u == MeasurementUnit.inches
                  ? 'Inches'
                  : 'Centimeters';
            } else {
              labelText = u.symbol;
            }
            return ButtonSegment<MeasurementUnit>(
              value: u,
              tooltip: u.label,
              label: _buildSegmentLabel(
                text: labelText,
                scaleDownIfTight: compactScaleDown,
                fontSize: fontSize,
              ),
            );
          })
          .toList(growable: false),
      selected: <MeasurementUnit>{unit},
      onSelectionChanged: _onUnitChanged,
    );
  }

  Widget _buildOrientationSelector({
    required ChartOrientation orientation,
    required double effectiveWidth,
    required bool useCompactTouch,
  }) {
    final bool compactScaleDown = effectiveWidth < 225.0;
    final double fontSize = useCompactTouch ? 12.5 : 11.5;

    return SegmentedButton<ChartOrientation>(
      key: const Key('dimensions_orientation_selector'),
      showSelectedIcon: false,
      style: _segmentedButtonStyle(useCompactTouch),
      segments: ChartOrientation.values
          .map((ChartOrientation o) {
            final String labelText = effectiveWidth >= 312.0
                ? o.label
                : o.shortLabel;
            return ButtonSegment<ChartOrientation>(
              value: o,
              tooltip: o.label,
              label: _buildSegmentLabel(
                text: labelText,
                scaleDownIfTight: compactScaleDown,
                fontSize: fontSize,
              ),
            );
          })
          .toList(growable: false),
      selected: <ChartOrientation>{orientation},
      onSelectionChanged: _onOrientationChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ChartDimensions dims = widget.repository.dimensions;
    final MeasurementUnit unit = dims.unit;
    final ThemeData theme = Theme.of(context);
    final CrosslyThemeExtension tokens = AppTheme.tokensOf(context);
    final bool useCompactTouch = ResponsiveLayout.useCompactTouchTargets(
      context,
    );
    final bool hasInputError = _fields.any(
      (_DimensionFieldState f) => f.errorText != null,
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final EdgeInsets panelPadding = ResponsiveLayout.panelPadding(
          context,
          containerWidth: constraints.maxWidth,
        );
        final double sectionSpacing = ResponsiveLayout.sectionSpacing(
          context,
          containerWidth: constraints.maxWidth,
        );
        final double innerWidth = math.max(
          0.0,
          constraints.maxWidth - panelPadding.horizontal,
        );
        final double textScale = math.max(
          1.0,
          MediaQuery.textScalerOf(context).scale(12.0) / 12.0,
        );
        final double effectiveInnerWidth = innerWidth / textScale;
        final bool useTwoColumnCompact =
            constraints.maxWidth >= 460.0 &&
            constraints.maxHeight.isFinite &&
            constraints.maxHeight < 280.0 &&
            effectiveInnerWidth >= 400.0;
        final bool stackLengths = effectiveInnerWidth < 300.0;

        final Widget heightField = _LengthField(
          field: _heightField,
          label: 'Height (${unit.symbol})',
          unit: unit,
          textInputAction: TextInputAction.next,
          onChanged: (String v) => _onFieldChanged(_heightField, v, 'Height'),
          onSubmitted: (_) => _onFieldSubmitted(_heightField, minDecimals: 1),
        );
        final Widget widthField = _LengthField(
          field: _widthField,
          label: 'Width (${unit.symbol})',
          unit: unit,
          textInputAction: TextInputAction.next,
          onChanged: (String v) => _onFieldChanged(_widthField, v, 'Width'),
          onSubmitted: (_) => _onFieldSubmitted(_widthField, minDecimals: 1),
        );
        final Widget boxSizeField = _LengthField(
          field: _boxSizeField,
          label: 'Single Grid Box Size (${unit.symbol})',
          unit: unit,
          textInputAction: TextInputAction.done,
          onChanged: (String v) =>
              _onFieldChanged(_boxSizeField, v, 'Box size'),
          onSubmitted: (_) => _onFieldSubmitted(
            _boxSizeField,
            minDecimals: _boxSizeMinDecimals(dims.boxSize, unit),
            unfocusOnSubmit: true,
          ),
        );

        final Widget statusSection;
        if (hasInputError) {
          statusSection = _StatusBanner(
            bannerKey: const Key('dimensions_validation_banner'),
            icon: Icons.error_outline_rounded,
            backgroundColor: theme.colorScheme.errorContainer,
            borderColor: theme.colorScheme.error,
            textColor: theme.colorScheme.onErrorContainer,
            message:
                'Invalid dimension ignored. Active grid remains ${dims.rows} × ${dims.columns} (${MeasurementUtils.formatWithUnit(dims.actualHeight, unit)} × ${MeasurementUtils.formatWithUnit(dims.actualWidth, unit)}).',
            actionLabel: 'Revert',
            onAction: _revertInvalidFields,
          );
        } else if (dims.wasClamped) {
          statusSection = _StatusBanner(
            bannerKey: const Key('dimensions_validation_banner'),
            icon: Icons.warning_amber_rounded,
            backgroundColor: tokens.warningContainer,
            borderColor: tokens.warningBorder,
            textColor: tokens.onWarningContainer,
            message: dims.wasClampedHigh
                ? 'Clamped to ${ChartDimensions.maxAxis} boxes max per side (requested ${dims.rawRows} × ${dims.rawColumns}, active ${dims.rows} × ${dims.columns}).'
                : 'Box size exceeds length; clamped to minimum 1 box (${dims.rows} × ${dims.columns}).',
          );
        } else {
          statusSection = _DimensionsSummaryCard(dims: dims);
        }

        final Widget header = _SectionHeader(
          icon: Icons.straighten_rounded,
          title: 'Chart Dimensions',
          trailing: Text(
            '${dims.rows} × ${dims.columns}',
            style: AppTheme.tabularStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
        );

        final List<Widget> bodyChildren;
        if (useTwoColumnCompact) {
          const double colGap = 12.0;
          final double effectiveColWidth =
              ((innerWidth - colGap) / 2.0) / textScale;
          bodyChildren = <Widget>[
            header,
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        'Measurement Unit',
                        style: theme.textTheme.labelMedium,
                      ),
                      const SizedBox(height: 5),
                      _buildUnitSelector(
                        unit: unit,
                        effectiveWidth: effectiveColWidth,
                        useCompactTouch: useCompactTouch,
                      ),
                      const SizedBox(height: 10),
                      Text('Orientation', style: theme.textTheme.labelMedium),
                      const SizedBox(height: 5),
                      _buildOrientationSelector(
                        orientation: dims.orientation,
                        effectiveWidth: effectiveColWidth,
                        useCompactTouch: useCompactTouch,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: colGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      heightField,
                      const SizedBox(height: 8),
                      widthField,
                      const SizedBox(height: 8),
                      boxSizeField,
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            statusSection,
          ];
        } else {
          bodyChildren = <Widget>[
            header,
            SizedBox(height: sectionSpacing),
            Text('Measurement Unit', style: theme.textTheme.labelMedium),
            const SizedBox(height: 6),
            _buildUnitSelector(
              unit: unit,
              effectiveWidth: effectiveInnerWidth,
              useCompactTouch: useCompactTouch,
            ),
            SizedBox(height: sectionSpacing),
            if (stackLengths) ...<Widget>[
              heightField,
              const SizedBox(height: 10),
              widthField,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: heightField),
                  const SizedBox(width: 8),
                  Expanded(child: widthField),
                ],
              ),
            const SizedBox(height: 10),
            boxSizeField,
            SizedBox(height: sectionSpacing),
            Text('Orientation', style: theme.textTheme.labelMedium),
            const SizedBox(height: 6),
            _buildOrientationSelector(
              orientation: dims.orientation,
              effectiveWidth: effectiveInnerWidth,
              useCompactTouch: useCompactTouch,
            ),
            SizedBox(height: sectionSpacing),
            statusSection,
          ];
        }

        return AdaptiveScrollView(
          key: const PageStorageKey<String>('dimensions_panel_scroll'),
          padding: panelPadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: bodyChildren,
          ),
        );
      },
    );
  }
}

class _LengthField extends StatelessWidget {
  const _LengthField({
    required this.field,
    required this.label,
    required this.unit,
    required this.textInputAction,
    required this.onChanged,
    required this.onSubmitted,
  });

  final _DimensionFieldState field;
  final String label;
  final MeasurementUnit unit;
  final TextInputAction textInputAction;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: field.widgetKey,
      controller: field.controller,
      focusNode: field.focusNode,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: textInputAction,
      autocorrect: false,
      enableSuggestions: false,
      inputFormatters: <TextInputFormatter>[AppInputFormatters.decimalNumber()],
      style: AppTheme.tabularStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface,
      ),
      decoration: InputDecoration(
        labelText: label,
        suffixText: unit.suffix.trimLeft(),
        suffixStyle: AppTheme.tabularStyle(
          fontSize: 12.5,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        errorText: field.errorText,
        errorMaxLines: 3,
      ),
      onChanged: onChanged,
      onSubmitted: onSubmitted,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 17, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.bannerKey,
    required this.icon,
    required this.backgroundColor,
    required this.borderColor,
    required this.textColor,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final Key bannerKey;
  final IconData icon;
  final Color backgroundColor;
  final Color borderColor;
  final Color textColor;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final bool useCompactTouch = ResponsiveLayout.useCompactTouchTargets(
      context,
    );
    return Container(
      key: bannerKey,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor.withValues(alpha: 0.55)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 16, color: textColor),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  message,
                  style: AppTheme.tabularStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: textColor,
                    height: 1.35,
                  ),
                ),
                if (actionLabel != null && onAction != null) ...<Widget>[
                  const SizedBox(height: 6),
                  OutlinedButton(
                    onPressed: onAction,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textColor,
                      side: BorderSide(
                        color: borderColor.withValues(alpha: 0.65),
                      ),
                      backgroundColor: Colors.transparent,
                      padding: EdgeInsets.symmetric(
                        horizontal: useCompactTouch ? 14 : 10,
                        vertical: useCompactTouch ? 8 : 4,
                      ),
                      minimumSize: Size(0, useCompactTouch ? 44 : 30),
                      tapTargetSize: useCompactTouch
                          ? MaterialTapTargetSize.padded
                          : MaterialTapTargetSize.shrinkWrap,
                      textStyle: TextStyle(
                        fontSize: useCompactTouch ? 12.5 : 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(actionLabel!),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DimensionsSummaryCard extends StatelessWidget {
  const _DimensionsSummaryCard({required this.dims});

  final ChartDimensions dims;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final CrosslyThemeExtension tokens = AppTheme.tokensOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: tokens.panelCardFill,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tokens.panelCardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${dims.rows} rows × ${dims.columns} cols (${MeasurementUtils.formatBoxCount(dims.totalBoxes)} boxes)',
            style: AppTheme.tabularStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Actual size: ${MeasurementUtils.formatWithUnit(dims.actualHeight, dims.unit)} H × ${MeasurementUtils.formatWithUnit(dims.actualWidth, dims.unit)} W',
            style: AppTheme.tabularStyle(
              fontSize: 11.5,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
