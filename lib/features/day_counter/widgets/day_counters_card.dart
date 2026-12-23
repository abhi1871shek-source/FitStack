import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../models/day_counter.dart';
import '../providers/day_counter_provider.dart';
import '../screens/day_counters_screen.dart';
import 'day_counter_dialog.dart';

class DayCountersCard extends ConsumerWidget {
  const DayCountersCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(dayCountersProvider);
    final cardBg = AppColors.ofCardSurface(context);
    final borderColor = AppColors.ofBorderSubdued(context);
    final textPrimary = AppColors.ofTextPrimary(context);
    final textMuted = AppColors.ofTextMuted(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final counters = state.counters;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DayCountersScreen()),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Card Header: Icon + Title + Manage Action
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.timer_outlined,
                          size: 16,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Flexible(
                        child: Text(
                          'DAY COUNTERS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      if (counters.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.ofSurfaceSubdued(context),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${counters.length}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: textMuted,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      counters.isNotEmpty ? 'Manage' : '+ Add',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Card Content
            if (state.isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 8.0),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2),
                  ),
                ),
              )
            else if (counters.isEmpty)
              _buildEmptyPrompt(context, textPrimary, textMuted)
            else if (counters.length == 1)
              _buildSingleCounterView(context, counters.first, textPrimary, textMuted, isDark)
            else
              _buildMultiCounterView(context, counters, textPrimary, textMuted, isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyPrompt(BuildContext context, Color textPrimary, Color textMuted) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Track milestone days or count down',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Starts at Day 1 or counts down to goal days.',
                style: TextStyle(
                  fontSize: 11,
                  color: textMuted,
                ),
              ),
            ],
          ),
        ),
        ElevatedButton(
          onPressed: () {
            showDialog(
              context: context,
              builder: (_) => const DayCounterDialog(),
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            elevation: 0,
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text('Create', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _buildSingleCounterView(
    BuildContext context,
    DayCounter counter,
    Color textPrimary,
    Color textMuted,
    bool isDark,
  ) {
    return _buildCounterTile(
      context: context,
      counter: counter,
      textPrimary: textPrimary,
      isFullWidth: true,
    );
  }

  Widget _buildMultiCounterView(
    BuildContext context,
    List<DayCounter> counters,
    Color textPrimary,
    Color textMuted,
    bool isDark,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: counters
            .map(
              (counter) => Padding(
                padding: const EdgeInsets.only(right: 10),
                child: _buildCounterTile(
                  context: context,
                  counter: counter,
                  textPrimary: textPrimary,
                  isFullWidth: false,
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildCounterTile({
    required BuildContext context,
    required DayCounter counter,
    required Color textPrimary,
    required bool isFullWidth,
  }) {
    final isCountUp = counter.mode == DayCounterMode.countup;
    final accentColor = isCountUp ? AppColors.primary : Colors.orange;
    final isDone = counter.isCompleted;
    final valueColor = isDone ? Colors.green : accentColor;

    return Container(
      width: isFullWidth ? double.infinity : null,
      constraints: isFullWidth ? null : const BoxConstraints(minWidth: 132, maxWidth: 172),
      padding: EdgeInsets.symmetric(
        horizontal: isFullWidth ? 16 : 14,
        vertical: isFullWidth ? 16 : 12,
      ),
      decoration: BoxDecoration(
        color: AppColors.ofSurfaceSubdued(context).withOpacity(0.6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.ofBorderSubdued(context),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            counter.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isFullWidth ? 13 : 12,
              fontWeight: FontWeight.w600,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            counter.displayValue,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isFullWidth ? 24 : 20,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
