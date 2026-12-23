import 'package:flutter/material.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';

/// Shared reminder offset selector supporting No reminder, presets
/// (5, 10, 15, 30, 60 minutes), and a validated custom input (1..180 minutes).
class ReminderPickerField extends StatefulWidget {
  static const List<int> presets = [5, 10, 15, 30, 60];
  static const int customOptionValue = -1;
  static const int minCustomMinutes = 1;
  static const int maxCustomMinutes = 180;

  final int? initialMinutes;
  final ValueChanged<int?> onChanged;

  const ReminderPickerField({
    super.key,
    required this.initialMinutes,
    required this.onChanged,
  });

  /// Validates a raw string entered into the custom minutes input.
  static String? validateCustomMinutes(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Enter minutes ($minCustomMinutes–$maxCustomMinutes)';
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null) {
      return 'Enter a whole number ($minCustomMinutes–$maxCustomMinutes)';
    }
    if (parsed < minCustomMinutes || parsed > maxCustomMinutes) {
      return 'Must be between $minCustomMinutes and $maxCustomMinutes minutes';
    }
    return null;
  }

  /// Parses [raw] into a valid integer in [1, 180], or returns null if invalid.
  static int? parseValidCustomMinutes(String? raw) {
    if (validateCustomMinutes(raw) != null) return null;
    return int.parse(raw!.trim());
  }

  @override
  State<ReminderPickerField> createState() => _ReminderPickerFieldState();
}

class _ReminderPickerFieldState extends State<ReminderPickerField> {
  late int? _dropdownValue;
  late TextEditingController _customController;
  bool _isCustom = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialMinutes;
    if (initial == null || ReminderPickerField.presets.contains(initial)) {
      _dropdownValue = initial;
      _isCustom = false;
      _customController = TextEditingController();
    } else {
      _dropdownValue = ReminderPickerField.customOptionValue;
      _isCustom = true;
      _customController = TextEditingController(text: '$initial');
    }
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  DropdownMenuItem<int?> _buildPresetItem(int minutes) {
    return DropdownMenuItem<int?>(
      value: minutes,
      child: Row(
        children: [
          const Icon(Icons.notifications_active, size: 16, color: AppColors.primary),
          const SizedBox(width: 6),
          Text('$minutes minutes before'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<int?>(
          value: _dropdownValue,
          items: [
            const DropdownMenuItem<int?>(
              value: null,
              child: Text('No reminder'),
            ),
            ...ReminderPickerField.presets.map(_buildPresetItem),
            const DropdownMenuItem<int?>(
              value: ReminderPickerField.customOptionValue,
              child: Row(
                children: [
                  Icon(Icons.edit_notifications_outlined, size: 16, color: AppColors.primary),
                  SizedBox(width: 6),
                  Text('Custom...'),
                ],
              ),
            ),
          ],
          onChanged: (val) async {
            if (val == ReminderPickerField.customOptionValue) {
              final parsed = ReminderPickerField.parseValidCustomMinutes(_customController.text);
              setState(() {
                _dropdownValue = ReminderPickerField.customOptionValue;
                _isCustom = true;
              });
              widget.onChanged(parsed);
            } else {
              setState(() {
                _dropdownValue = val;
                _isCustom = false;
              });
              widget.onChanged(val);
              if (val != null) {
                await NotificationService.instance.requestPermission(context);
              }
            }
          },
          decoration: const InputDecoration(
            labelText: 'Reminder Notification',
            helperText: 'Fires before scheduled habit time',
            helperStyle: TextStyle(fontSize: 10),
          ),
        ),
        if (_isCustom) ...[
          const SizedBox(height: 10),
          TextFormField(
            controller: _customController,
            keyboardType: TextInputType.number,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: ReminderPickerField.validateCustomMinutes,
            onChanged: (raw) {
              widget.onChanged(ReminderPickerField.parseValidCustomMinutes(raw));
            },
            decoration: const InputDecoration(
              labelText: 'Custom minutes before',
              hintText: 'Whole number (1–180)',
              suffixText: 'min',
            ),
          ),
        ],
      ],
    );
  }
}
