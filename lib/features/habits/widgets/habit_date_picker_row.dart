import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

/// Shared date picker row used inside Add/Edit Habit dialogs for selecting
/// a one-time task's due date or a recurring habit's start date.
class HabitDatePickerRow extends StatelessWidget {
  final DateTime selectedDate;
  final bool isRecurring;
  final ValueChanged<DateTime> onDateSelected;

  const HabitDatePickerRow({
    super.key,
    required this.selectedDate,
    required this.isRecurring,
    required this.onDateSelected,
  });

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  String _formatLabel(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final target = DateTime(dt.year, dt.month, dt.day);

    if (target == today) return 'Today';
    if (target == tomorrow) return 'Tomorrow';
    return '${_months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: selectedDate,
          firstDate: DateTime(2020),
          lastDate: DateTime(2035),
        );
        if (picked != null) {
          onDateSelected(DateTime(picked.year, picked.month, picked.day));
        }
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.ofSurfaceSubdued(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.ofBorderSubdued(context)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.calendar_today, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  isRecurring ? 'Starts On' : 'Due Date',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.ofTextSecondary(context),
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.ofCardSurface(context),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.primary.withOpacity(0.4)),
              ),
              child: Text(
                _formatLabel(selectedDate),
                style: const TextStyle(
                  fontSize: 13,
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
