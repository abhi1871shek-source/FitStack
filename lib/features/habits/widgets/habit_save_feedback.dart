import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/theme/app_colors.dart';

/// Formats habit persistence failures into a concise, user-facing dialog error.
String formatHabitSaveError(Object error) {
  if (error is PostgrestException) {
    final msg = error.message.trim();
    if (error.code == '23514' ||
        msg.contains('habits_reminder_minutes_before_check')) {
      return 'This reminder offset is not allowed by the database yet. Use 5 or 10 minutes, or run the reminder constraint SQL in Supabase.';
    }
    if (msg.isNotEmpty) {
      return msg;
    }
  }

  final raw = error.toString().replaceFirst(RegExp(r'^Exception:\s*'), '').trim();
  if (raw.isEmpty) {
    return 'Failed to save habit. Please try again.';
  }
  return raw;
}

/// Inline error callout rendered inside Add/Edit Habit dialogs when saving fails.
class HabitDialogErrorBanner extends StatelessWidget {
  final String message;

  const HabitDialogErrorBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.red.withOpacity(0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.error_outline, size: 16, color: Colors.redAccent),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFFFCA5A5)
                    : const Color(0xFFB91C1C),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Primary submit button for Add/Edit Habit dialogs with loading state.
class HabitDialogSubmitButton extends StatelessWidget {
  final bool isSaving;
  final String label;
  final VoidCallback onPressed;

  const HabitDialogSubmitButton({
    super.key,
    required this.isSaving,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      onPressed: isSaving ? null : onPressed,
      child: isSaving
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : Text(label),
    );
  }
}
