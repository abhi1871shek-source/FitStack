import 'package:flutter/material.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';

/// Shared reminder offset selector displaying a single tappable row
/// (`Reminder: 15 min before` / `Reminder: No reminder`) that opens a
/// Material time-picker-styled dialog with numeric Hours + Minutes inputs
/// and quick preset chips (1..180 minutes, or `No reminder` -> `null`).
class ReminderPickerField extends StatefulWidget {
  static const List<int> presets = [5, 10, 15, 30, 60];
  static const int minMinutes = 1;
  static const int maxMinutes = 180;

  final int? initialMinutes;
  final ValueChanged<int?> onChanged;

  const ReminderPickerField({
    super.key,
    required this.initialMinutes,
    required this.onChanged,
  });

  /// Validates hour & minute numeric inputs as a combined whole-number offset in [1, 180].
  static String? validateHoursAndMinutes(String? hoursRaw, String? minutesRaw) {
    final hText = (hoursRaw ?? '').trim();
    final mText = (minutesRaw ?? '').trim();
    final int? h = hText.isEmpty ? 0 : int.tryParse(hText);
    final int? m = mText.isEmpty ? 0 : int.tryParse(mText);
    if (h == null || m == null || h < 0 || m < 0) {
      return 'Enter whole numbers for hours and minutes';
    }
    if (hText.isEmpty && mText.isEmpty) {
      return 'Enter between $minMinutes and $maxMinutes minutes (up to 3h 0m)';
    }
    final total = (h * 60) + m;
    if (total < minMinutes || total > maxMinutes) {
      return 'Must be between $minMinutes and $maxMinutes minutes (up to 3h 0m)';
    }
    return null;
  }

  /// Parses [hoursRaw] and [minutesRaw] into total minutes in [1, 180], or null if invalid.
  static int? parseTotalMinutes(String? hoursRaw, String? minutesRaw) {
    if (validateHoursAndMinutes(hoursRaw, minutesRaw) != null) return null;
    final h = (hoursRaw ?? '').trim().isEmpty ? 0 : int.parse(hoursRaw!.trim());
    final m = (minutesRaw ?? '').trim().isEmpty ? 0 : int.parse(minutesRaw!.trim());
    return (h * 60) + m;
  }

  @override
  State<ReminderPickerField> createState() => _ReminderPickerFieldState();
}

class _ReminderPickerFieldState extends State<ReminderPickerField> {
  int? _currentMinutes;

  @override
  void initState() {
    super.initState();
    _currentMinutes = widget.initialMinutes;
  }

  @override
  void didUpdateWidget(covariant ReminderPickerField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialMinutes != widget.initialMinutes &&
        widget.initialMinutes != _currentMinutes) {
      _currentMinutes = widget.initialMinutes;
    }
  }

  String _formatRowLabel(int? minutes) {
    if (minutes == null) return 'Reminder: No reminder';
    return 'Reminder: $minutes min before';
  }

  Future<void> _openPickerDialog() async {
    final result = await showDialog<_ReminderDialogResult>(
      context: context,
      builder: (_) => _ReminderOffsetDialog(initialMinutes: _currentMinutes),
    );
    if (result == null) return; // Cancelled

    setState(() => _currentMinutes = result.minutes);
    widget.onChanged(result.minutes);
    if (result.minutes != null && mounted) {
      await NotificationService.instance.requestPermission(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSet = _currentMinutes != null;
    final textPrimary = AppColors.ofTextPrimary(context);
    final textMuted = AppColors.ofTextMuted(context);

    return InkWell(
      onTap: _openPickerDialog,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.ofSurfaceSubdued(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.ofBorderSubdued(context)),
        ),
        child: Row(
          children: [
            Icon(
              isSet ? Icons.notifications_active : Icons.notifications_off_outlined,
              size: 18,
              color: isSet ? AppColors.primary : textMuted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _formatRowLabel(_currentMinutes),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isSet ? textPrimary : textMuted,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.ofCardSurface(context),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.primary.withOpacity(0.4)),
              ),
              child: Text(
                isSet ? 'Change' : 'Set',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReminderDialogResult {
  final int? minutes;
  const _ReminderDialogResult(this.minutes);
}

class _ReminderOffsetDialog extends StatefulWidget {
  final int? initialMinutes;

  const _ReminderOffsetDialog({required this.initialMinutes});

  @override
  State<_ReminderOffsetDialog> createState() => _ReminderOffsetDialogState();
}

class _ReminderOffsetDialogState extends State<_ReminderOffsetDialog> {
  late final TextEditingController _hoursController;
  late final TextEditingController _minutesController;

  @override
  void initState() {
    super.initState();
    final seed = widget.initialMinutes ?? 10;
    _hoursController = TextEditingController(text: '${seed ~/ 60}');
    _minutesController = TextEditingController(text: '${seed % 60}');
  }

  @override
  void dispose() {
    _hoursController.dispose();
    _minutesController.dispose();
    super.dispose();
  }

  void _applyPreset(int totalMinutes) {
    setState(() {
      _hoursController.text = '${totalMinutes ~/ 60}';
      _minutesController.text = '${totalMinutes % 60}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final validationError = ReminderPickerField.validateHoursAndMinutes(
      _hoursController.text,
      _minutesController.text,
    );
    final totalMinutes = ReminderPickerField.parseTotalMinutes(
      _hoursController.text,
      _minutesController.text,
    );
    final cardColor = AppColors.ofCardSurface(context);
    final surfaceSubdued = AppColors.ofSurfaceSubdued(context);
    final borderSubdued = AppColors.ofBorderSubdued(context);
    final textPrimary = AppColors.ofTextPrimary(context);
    final textMuted = AppColors.ofTextMuted(context);

    return AlertDialog(
      backgroundColor: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'REMINDER OFFSET',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.9,
              color: textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            totalMinutes != null
                ? '$totalMinutes ${totalMinutes == 1 ? 'minute' : 'minutes'} before'
                : 'Enter 1–180 minutes before',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: totalMinutes != null ? AppColors.primary : Colors.redAccent,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Material time-picker-inspired Hours : Minutes numeric entry boxes
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      TextField(
                        controller: _hoursController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: surfaceSubdued,
                          contentPadding: const EdgeInsets.symmetric(vertical: 14),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: borderSubdued),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.primary, width: 2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Hours',
                        style: TextStyle(fontSize: 11, color: textMuted),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                  child: Text(
                    ':',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      TextField(
                        controller: _minutesController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: surfaceSubdued,
                          contentPadding: const EdgeInsets.symmetric(vertical: 14),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: borderSubdued),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.primary, width: 2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Minutes',
                        style: TextStyle(fontSize: 11, color: textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (validationError != null) ...[
              const SizedBox(height: 10),
              Text(
                validationError,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text(
              'Quick presets',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: textMuted,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: ReminderPickerField.presets.map((preset) {
                final isSelected = totalMinutes == preset;
                return ChoiceChip(
                  label: Text('${preset}m'),
                  selected: isSelected,
                  selectedColor: AppColors.primary.withOpacity(0.18),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isSelected ? AppColors.primary : textPrimary,
                  ),
                  side: BorderSide(
                    color: isSelected ? AppColors.primary : borderSubdued,
                  ),
                  onSelected: (_) => _applyPreset(preset),
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, const _ReminderDialogResult(null)),
          child: const Text(
            'No reminder',
            style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: TextStyle(color: textMuted)),
            ),
            const SizedBox(width: 4),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: totalMinutes == null
                  ? null
                  : () => Navigator.pop(context, _ReminderDialogResult(totalMinutes)),
              child: const Text('Set'),
            ),
          ],
        ),
      ],
    );
  }
}
