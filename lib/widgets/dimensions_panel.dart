import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/chart_controller.dart';
import '../models/chart_models.dart';
import '../theme/app_theme.dart';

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

  bool normalizeOnBlur(MeasurementUnit unit, {required int minDecimals}) {
    final double? parsed = MeasurementUtils.parsePositiveNumber(
      controller.text,
    );
    if (parsed == null) {
      return false;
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
/// physical chart dimensions, single box size, orientation switching,
/// and major counting grid lines.
class DimensionsPanel extends StatefulWidget {
  const DimensionsPanel({super.key, required this.controller});

  final ChartController controller;

  @override
  State<DimensionsPanel> createState() => _DimensionsPanelState();
}

class _DimensionsPanelState extends State<DimensionsPanel> {
  late final _DimensionFieldState _widthField;
  late final _DimensionFieldState _heightField;
  late final _DimensionFieldState _boxSizeField;
  late final List<_DimensionFieldState> _fields;

  late ChartDimensions _lastSyncedDimensions;
  late MajorGridInterval _lastSyncedGridInterval;
  bool _isApplyingFieldEdit = false;

  @override
  void initState() {
    super.initState();
    final ChartDimensions dims = widget.controller.dimensions;
    _lastSyncedDimensions = dims;
    _lastSyncedGridInterval = widget.controller.majorGridInterval;

    _widthField = _DimensionFieldState(
      widgetKey: const Key('dimensions_width_input'),
      initialValue: dims.width,
      initialUnit: dims.unit,
      initialMinDecimals: 1,
      onValidApply: (double v) =>
          widget.controller.updateDimensions(width: v),
    );
    _heightField = _DimensionFieldState(
      widgetKey: const Key('dimensions_height_input'),
      initialValue: dims.height,
      initialUnit: dims.unit,
      initialMinDecimals: 1,
      onValidApply: (double v) =>
          widget.controller.updateDimensions(height: v),
    );
    _boxSizeField = _DimensionFieldState(
      widgetKey: const Key('dimensions_box_size_input'),
      initialValue: dims.boxSize,
      initialUnit: dims.unit,
      initialMinDecimals: _boxSizeMinDecimals(dims.boxSize, dims.unit),
      onValidApply: (double v) =>
          widget.controller.updateDimensions(boxSize: v),
    );

    _fields = <_DimensionFieldState>[
      _widthField,
      _heightField,
      _boxSizeField,
    ];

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
          widget.controller.dimensions.boxSize,
          widget.controller.dimensions.unit,
        ),
      ),
    );

    widget.controller.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(covariant DimensionsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
      _syncAllFields(widget.controller.dimensions, force: true);
      _lastSyncedDimensions = widget.controller.dimensions;
      _lastSyncedGridInterval = widget.controller.majorGridInterval;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    for (final _DimensionFieldState field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  int _boxSizeMinDecimals(double value, MeasurementUnit unit) {
    return (unit == MeasurementUnit.inches || value < 1.0) ? 2 : 1;
  }

  void _handleControllerChanged() {
    final ChartDimensions dims = widget.controller.dimensions;
    final MajorGridInterval gridInterval = widget.controller.majorGridInterval;

    final bool dimsChanged = dims != _lastSyncedDimensions;
    final bool gridChanged = gridInterval != _lastSyncedGridInterval;

    if (!dimsChanged && !gridChanged) {
      return;
    }

    if (dimsChanged && !_isApplyingFieldEdit) {
      final bool unitChanged = dims.unit != _lastSyncedDimensions.unit;
      _syncAllFields(dims, force: unitChanged);
    }

    _lastSyncedDimensions = dims;
    _lastSyncedGridInterval = gridInterval;
    if (mounted) {
      setState(() {});
    }
  }

  void _syncAllFields(ChartDimensions dims, {required bool force}) {
    _widthField.syncFrom(
      dims.width,
      dims.unit,
      minDecimals: 1,
      force: force,
    );
    _heightField.syncFrom(
      dims.height,
      dims.unit,
      minDecimals: 1,
      force: force,
    );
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
        field.normalizeOnBlur(
          widget.controller.unit,
          minDecimals: minDecimals,
        )) {
      setState(() {});
    }
  }

  void _onFieldChanged(
    _DimensionFieldState field,
    String raw,
    String invalidLabel,
  ) {
    final double? parsed = MeasurementUtils.parsePositiveNumber(raw);
    final ChartDimensions dims = widget.controller.dimensions;
    final String? error;
    if (field == _widthField) {
      error = MeasurementUtils.validateLength(
        parsed,
        boxSize: dims.boxSize,
        unit: dims.unit,
        label: invalidLabel,
        maxAxis: ChartDimensions.maxAxis,
      );
    } else if (field == _heightField) {
      error = MeasurementUtils.validateLength(
        parsed,
        boxSize: dims.boxSize,
        unit: dims.unit,
        label: invalidLabel,
        maxAxis: ChartDimensions.maxAxis,
      );
    } else {
      error = MeasurementUtils.validateBoxSize(
        parsed,
        width: dims.width,
        height: dims.height,
        unit: dims.unit,
        maxAxis: ChartDimensions.maxAxis,
      );
    }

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

  void _revalidateOtherFields(_DimensionFieldState editedField) {
    final ChartDimensions dims = widget.controller.dimensions;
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
      if (err == null && w != null) {
        _widthField.onValidApply(w);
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
      if (err == null && h != null) {
        _heightField.onValidApply(h);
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
      if (err == null && b != null) {
        _boxSizeField.onValidApply(b);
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
    widget.controller.setMeasurementUnit(selection.first);
  }

  void _onOrientationChanged(Set<ChartOrientation> selection) {
    if (selection.isEmpty) {
      return;
    }
    FocusScope.of(context).unfocus();
    widget.controller.setOrientation(selection.first);
  }

  @override
  Widget build(BuildContext context) {
    final ChartDimensions dims = widget.controller.dimensions;
    final MeasurementUnit unit = dims.unit;
    final ThemeData theme = Theme.of(context);
    final bool hasInputError = _fields.any(
      (_DimensionFieldState f) => f.errorText != null,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _SectionHeader(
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
          ),
          const SizedBox(height: 10),
          Text(
            'Measurement Unit',
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: 6),
          SegmentedButton<MeasurementUnit>(
            key: const Key('dimensions_unit_selector'),
            showSelectedIcon: false,
            segments: MeasurementUnit.values.map((MeasurementUnit u) {
              return ButtonSegment<MeasurementUnit>(
                value: u,
                label: Text(
                  u.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                  ),
                ),
              );
            }).toList(growable: false),
            selected: <MeasurementUnit>{unit},
            onSelectionChanged: _onUnitChanged,
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: _LengthField(
                  field: _heightField,
                  label: 'Height (${unit.symbol})',
                  unit: unit,
                  onChanged: (String v) =>
                      _onFieldChanged(_heightField, v, 'Height'),
                  onSubmitted: (_) => _heightField.normalizeOnBlur(
                    unit,
                    minDecimals: 1,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _LengthField(
                  field: _widthField,
                  label: 'Width (${unit.symbol})',
                  unit: unit,
                  onChanged: (String v) =>
                      _onFieldChanged(_widthField, v, 'Width'),
                  onSubmitted: (_) => _widthField.normalizeOnBlur(
                    unit,
                    minDecimals: 1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _LengthField(
            field: _boxSizeField,
            label: 'Single Grid Box Size (${unit.symbol})',
            unit: unit,
            onChanged: (String v) =>
                _onFieldChanged(_boxSizeField, v, 'Box size'),
            onSubmitted: (_) => _boxSizeField.normalizeOnBlur(
              unit,
              minDecimals: _boxSizeMinDecimals(dims.boxSize, unit),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Orientation',
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: 6),
          SegmentedButton<ChartOrientation>(
            key: const Key('dimensions_orientation_selector'),
            showSelectedIcon: false,
            segments: ChartOrientation.values.map((ChartOrientation o) {
              return ButtonSegment<ChartOrientation>(
                value: o,
                label: Text(
                  o.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                  ),
                ),
              );
            }).toList(growable: false),
            selected: <ChartOrientation>{dims.orientation},
            onSelectionChanged: _onOrientationChanged,
          ),
          const SizedBox(height: 12),
          if (hasInputError)
            _StatusBanner(
              bannerKey: const Key('dimensions_validation_banner'),
              icon: Icons.error_outline_rounded,
              backgroundColor: theme.colorScheme.errorContainer,
              borderColor: theme.colorScheme.error,
              textColor: theme.colorScheme.onErrorContainer,
              message:
                  'Invalid dimension ignored. Active grid remains ${dims.rows} × ${dims.columns} (${MeasurementUtils.formatWithUnit(dims.actualHeight, unit)} × ${MeasurementUtils.formatWithUnit(dims.actualWidth, unit)}).',
            )
          else if (dims.wasClamped)
            _StatusBanner(
              bannerKey: const Key('dimensions_validation_banner'),
              icon: Icons.warning_amber_rounded,
              backgroundColor: theme.brightness == Brightness.dark
                  ? const Color(0xFF3A2C16)
                  : AppTheme.warningAmberLight,
              borderColor: theme.brightness == Brightness.dark
                  ? const Color(0xFFE09F4D)
                  : AppTheme.warningAmber,
              textColor: theme.brightness == Brightness.dark
                  ? const Color(0xFFF6D59B)
                  : AppTheme.warningAmber,
              message: dims.wasClampedHigh
                  ? 'Clamped to ${ChartDimensions.maxAxis} boxes max per side (requested ${dims.rawRows} × ${dims.rawColumns}, active ${dims.rows} × ${dims.columns}).'
                  : 'Box size exceeds length; clamped to minimum 1 box (${dims.rows} × ${dims.columns}).',
            )
          else
            _DimensionsSummaryCard(dims: dims),
        ],
      ),
    );
  }
}

class _LengthField extends StatelessWidget {
  const _LengthField({
    required this.field,
    required this.label,
    required this.unit,
    required this.onChanged,
    required this.onSubmitted,
  });

  final _DimensionFieldState field;
  final String label;
  final MeasurementUnit unit;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: field.widgetKey,
      controller: field.controller,
      focusNode: field.focusNode,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
      ],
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
        errorMaxLines: 2,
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
  });

  final Key bannerKey;
  final IconData icon;
  final Color backgroundColor;
  final Color borderColor;
  final Color textColor;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: bannerKey,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 16, color: textColor),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              message,
              style: AppTheme.tabularStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: textColor,
                height: 1.3,
              ),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outline),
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
