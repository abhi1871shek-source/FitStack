import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/notification_service.dart';
import '../models/habit_item.dart';

/// Computes consecutive calendar days in [loggedDates] ending at [today]
/// (or at yesterday if [today] has not been logged yet).
int computeHabitStreakFromDates(Set<String> loggedDates, DateTime today) {
  if (loggedDates.isEmpty) return 0;

  final todayOnly = DateTime(today.year, today.month, today.day);
  final todayStr = formatLocalDateIso(todayOnly);
  final yesterday = todayOnly.subtract(const Duration(days: 1));
  final yesterdayStr = formatLocalDateIso(yesterday);

  DateTime cursor;
  if (loggedDates.contains(todayStr)) {
    cursor = todayOnly;
  } else if (loggedDates.contains(yesterdayStr)) {
    cursor = yesterday;
  } else {
    return 0;
  }

  int streak = 0;
  while (loggedDates.contains(formatLocalDateIso(cursor))) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return streak;
}

/// Builds the list of [HabitItem]s applicable on [targetDate], deriving
/// completion strictly from [completedHabitIdsOnDate] and streaks from [logsByHabit].
List<HabitItem> projectHabitsForDate({
  required List<Map<String, dynamic>> rawHabits,
  required DateTime targetDate,
  required Set<String> completedHabitIdsOnDate,
  required Map<String, Set<String>> logsByHabit,
  required DateTime today,
}) {
  final List<HabitItem> items = [];
  for (final row in rawHabits) {
    final habitId = row['id']?.toString() ?? '';
    final isDoneOnDate = completedHabitIdsOnDate.contains(habitId);
    final habitDates = logsByHabit[habitId] ?? const <String>{};
    final streak = computeHabitStreakFromDates(habitDates, today);
    final item = HabitItem.fromMap(
      row,
      isCompletedToday: isDoneOnDate,
      computedStreakDays: streak,
    );
    if (item.appliesToDate(targetDate)) {
      items.add(item);
    }
  }
  return items;
}

class HabitsState {
  /// Habits applying to [selectedDate] (used by To-Do).
  final List<HabitItem> habits;

  /// Habits applying to local today (used by Home & Progress).
  final List<HabitItem> todayHabits;

  /// Overall consecutive-day habit streak derived from habit_logs.
  final int currentStreak;

  final bool isLoading;
  final String? errorMessage;
  final DateTime selectedDate;
  final Set<String> completedDatesWithHabits;

  HabitsState({
    this.habits = const [],
    this.todayHabits = const [],
    this.currentStreak = 0,
    this.isLoading = false,
    this.errorMessage,
    DateTime? selectedDate,
    this.completedDatesWithHabits = const {},
  }) : selectedDate = selectedDate ?? DateTime.now();

  HabitsState copyWith({
    List<HabitItem>? habits,
    List<HabitItem>? todayHabits,
    int? currentStreak,
    bool? isLoading,
    String? errorMessage,
    DateTime? selectedDate,
    Set<String>? completedDatesWithHabits,
  }) {
    return HabitsState(
      habits: habits ?? this.habits,
      todayHabits: todayHabits ?? this.todayHabits,
      currentStreak: currentStreak ?? this.currentStreak,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      selectedDate: selectedDate ?? this.selectedDate,
      completedDatesWithHabits: completedDatesWithHabits ?? this.completedDatesWithHabits,
    );
  }
}

class HabitsNotifier extends Notifier<HabitsState> {
  SupabaseClient get _client => Supabase.instance.client;
  String? get _currentUserId => _client.auth.currentUser?.id;

  List<Map<String, dynamic>> _rawHabits = [];
  final Map<String, Set<String>> _logsByDate = {};
  final Map<String, Set<String>> _logsByHabit = {};

  @override
  HabitsState build() {
    _client.auth.onAuthStateChange.listen((data) {
      if (data.session != null) {
        fetchHabits();
      } else {
        _rawHabits = [];
        _logsByDate.clear();
        _logsByHabit.clear();
        state = HabitsState();
      }
    });

    Future.microtask(() => fetchHabits());

    return HabitsState(isLoading: true);
  }

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  HabitsState _buildProjectedState({
    required DateTime selectedDate,
    required bool isLoading,
    String? errorMessage,
  }) {
    final now = DateTime.now();
    final today = _dateOnly(now);
    final selected = _dateOnly(selectedDate);

    final selectedStr = formatLocalDateIso(selected);
    final todayStr = formatLocalDateIso(today);

    final selectedHabits = projectHabitsForDate(
      rawHabits: _rawHabits,
      targetDate: selected,
      completedHabitIdsOnDate: _logsByDate[selectedStr] ?? const <String>{},
      logsByHabit: _logsByHabit,
      today: today,
    );

    final todayHabits = projectHabitsForDate(
      rawHabits: _rawHabits,
      targetDate: today,
      completedHabitIdsOnDate: _logsByDate[todayStr] ?? const <String>{},
      logsByHabit: _logsByHabit,
      today: today,
    );

    final completedDates = _logsByDate.entries
        .where((e) => e.value.isNotEmpty)
        .map((e) => e.key)
        .toSet();

    final overallStreak = computeHabitStreakFromDates(completedDates, today);

    return HabitsState(
      habits: selectedHabits,
      todayHabits: todayHabits,
      currentStreak: overallStreak,
      isLoading: isLoading,
      errorMessage: errorMessage,
      selectedDate: selected,
      completedDatesWithHabits: completedDates,
    );
  }

  /// Set the selected date and reload habits/logs for that date.
  void setSelectedDate(DateTime newDate) {
    final normalized = _dateOnly(newDate);
    if (_rawHabits.isNotEmpty) {
      state = _buildProjectedState(selectedDate: normalized, isLoading: false);
    }
    fetchHabits(normalized);
  }

  /// Load user habits and per-date completion logs from Supabase.
  Future<void> fetchHabits([DateTime? targetDate]) async {
    final userId = _currentUserId;
    final selectedDate = _dateOnly(targetDate ?? state.selectedDate);

    if (userId == null) {
      _rawHabits = [];
      _logsByDate.clear();
      _logsByHabit.clear();
      state = HabitsState(
        isLoading: false,
        habits: const [],
        todayHabits: const [],
        currentStreak: 0,
        selectedDate: selectedDate,
      );
      return;
    }

    state = state.copyWith(
      isLoading: _rawHabits.isEmpty,
      errorMessage: null,
      selectedDate: selectedDate,
    );

    try {
      final habitsResponse = await _client
          .from('habits')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: true);

      _rawHabits = (habitsResponse as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();

      _logsByDate.clear();
      _logsByHabit.clear();

      try {
        final logsResponse = await _client
            .from('habit_logs')
            .select('habit_id, log_date')
            .eq('user_id', userId)
            .order('log_date', ascending: false);

        for (final row in (logsResponse as List)) {
          final logDate = row['log_date'].toString().split('T').first;
          final habitId = row['habit_id'].toString();
          _logsByDate.putIfAbsent(logDate, () => <String>{}).add(habitId);
          _logsByHabit.putIfAbsent(habitId, () => <String>{}).add(logDate);
        }
      } catch (e) {
        debugPrint('[HabitsNotifier] habit_logs lookup warning: $e');
      }

      state = _buildProjectedState(
        selectedDate: selectedDate,
        isLoading: false,
      );
    } catch (e, st) {
      debugPrint('[HabitsNotifier] Error fetching habits: $e\n$st');
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load habits from Supabase',
      );
    }
  }

  /// Create a new habit row in Supabase.
  Future<void> addHabit({
    required String title,
    required String timeOfDay,
    required String category,
    String? time,
    String? subtitle,
    int? reminderMinutesBefore,
    int? scheduledHour,
    int? scheduledMinute,
    bool isRecurring = true,
    DateTime? dueDate,
  }) async {
    final userId = _currentUserId;
    if (userId == null) return;

    final selected = _dateOnly(state.selectedDate);
    final effectiveDueDate = _dateOnly(dueDate ?? selected);

    final tempItem = HabitItem(
      id: '',
      title: title,
      timeOfDay: timeOfDay,
      category: category.isEmpty ? 'Habits' : category,
      time: time,
      subtitle: subtitle,
      isCompleted: false,
      streakDays: 0,
      reminderMinutesBefore: reminderMinutesBefore,
      scheduledHour: scheduledHour,
      scheduledMinute: scheduledMinute,
      isRecurring: isRecurring,
      dueDate: effectiveDueDate,
      createdAt: DateTime.now(),
    );

    try {
      final insertMap = tempItem.toMap(userId: userId);
      Map<String, dynamic> response;
      try {
        response = await _client
            .from('habits')
            .insert(insertMap)
            .select()
            .single();
      } catch (err) {
        debugPrint('[HabitsNotifier] Primary habit insert failed ($err).');
        rethrow;
      }

      _rawHabits = [..._rawHabits, Map<String, dynamic>.from(response)];
      state = _buildProjectedState(
        selectedDate: state.selectedDate,
        isLoading: false,
      );

      final newItem = HabitItem.fromMap(response);
      if (reminderMinutesBefore != null &&
          scheduledHour != null &&
          scheduledMinute != null) {
        NotificationService.instance.scheduleHabitReminder(newItem);
      }
    } catch (e) {
      debugPrint('[HabitsNotifier] Error adding habit: $e');
      state = state.copyWith(errorMessage: 'Failed to add habit to Supabase: $e');
      rethrow;
    }
  }

  /// Toggle completion for a habit on [targetDate] (defaults to [state.selectedDate])
  /// strictly via `habit_logs`. Never reads or modifies `habits.is_completed`.
  Future<void> toggleHabit(
    String id, [
    bool? forceCompleted,
    DateTime? targetDate,
  ]) async {
    final userId = _currentUserId;
    if (userId == null) return;

    final effectiveDate = _dateOnly(targetDate ?? state.selectedDate);
    final dateStr = formatLocalDateIso(effectiveDate);

    final currentlyDone = _logsByDate[dateStr]?.contains(id) ?? false;
    final newStatus = forceCompleted ?? !currentlyDone;
    if (newStatus == currentlyDone) return;

    // Optimistically update habit_logs index
    if (newStatus) {
      _logsByDate.putIfAbsent(dateStr, () => <String>{}).add(id);
      _logsByHabit.putIfAbsent(id, () => <String>{}).add(dateStr);
    } else {
      _logsByDate[dateStr]?.remove(id);
      if (_logsByDate[dateStr]?.isEmpty ?? false) {
        _logsByDate.remove(dateStr);
      }
      _logsByHabit[id]?.remove(dateStr);
      if (_logsByHabit[id]?.isEmpty ?? false) {
        _logsByHabit.remove(id);
      }
    }

    state = _buildProjectedState(
      selectedDate: state.selectedDate,
      isLoading: false,
    );

    try {
      if (newStatus) {
        await _client.from('habit_logs').upsert(
          {
            'habit_id': id,
            'user_id': userId,
            'log_date': dateStr,
          },
          onConflict: 'habit_id,log_date',
        );
      } else {
        await _client
            .from('habit_logs')
            .delete()
            .eq('habit_id', id)
            .eq('log_date', dateStr);
      }
    } catch (e) {
      debugPrint('[HabitsNotifier] Error toggling habit_logs: $e');
      // Revert optimistic log index on failure
      if (currentlyDone) {
        _logsByDate.putIfAbsent(dateStr, () => <String>{}).add(id);
        _logsByHabit.putIfAbsent(id, () => <String>{}).add(dateStr);
      } else {
        _logsByDate[dateStr]?.remove(id);
        if (_logsByDate[dateStr]?.isEmpty ?? false) {
          _logsByDate.remove(dateStr);
        }
        _logsByHabit[id]?.remove(dateStr);
        if (_logsByHabit[id]?.isEmpty ?? false) {
          _logsByHabit.remove(id);
        }
      }
      state = _buildProjectedState(
        selectedDate: state.selectedDate,
        isLoading: false,
        errorMessage: 'Failed to update habit completion',
      );
    }
  }

  /// Edit a habit in Supabase.
  Future<void> editHabit(
    String id, {
    required String title,
    required String timeOfDay,
    required String category,
    String? time,
    String? subtitle,
    int? reminderMinutesBefore,
    int? scheduledHour,
    int? scheduledMinute,
    bool isRecurring = true,
    DateTime? dueDate,
  }) async {
    final userId = _currentUserId;
    if (userId == null) return;

    final rawIndex = _rawHabits.indexWhere((r) => r['id']?.toString() == id);
    if (rawIndex == -1) return;

    final previousRaw = Map<String, dynamic>.from(_rawHabits[rawIndex]);
    final DateTime? effectiveDueDate = dueDate != null
        ? _dateOnly(dueDate)
        : parseLocalDateOnly(previousRaw['due_date']);

    final updateData = <String, dynamic>{
      'title': title,
      'time_of_day': timeOfDay,
      'category': category,
      'scheduled_time': time,
      'subtitle': subtitle,
      'reminder_minutes_before': reminderMinutesBefore,
      'scheduled_hour': scheduledHour,
      'scheduled_minute': scheduledMinute,
      'is_recurring': isRecurring,
      'due_date':
          effectiveDueDate != null ? formatLocalDateIso(effectiveDueDate) : null,
    };

    _rawHabits[rawIndex] = {...previousRaw, ...updateData};
    state = _buildProjectedState(
      selectedDate: state.selectedDate,
      isLoading: false,
    );

    try {
      await _client.from('habits').update(updateData).eq('id', id);

      final updatedItem = HabitItem.fromMap(_rawHabits[rawIndex]);
      if (reminderMinutesBefore != null &&
          scheduledHour != null &&
          scheduledMinute != null) {
        NotificationService.instance.scheduleHabitReminder(updatedItem);
      } else {
        NotificationService.instance.cancelHabitReminder(id);
      }
    } catch (e) {
      debugPrint('[HabitsNotifier] Error editing habit: $e');
      _rawHabits[rawIndex] = previousRaw;
      state = _buildProjectedState(
        selectedDate: state.selectedDate,
        isLoading: false,
        errorMessage: 'Failed to edit habit',
      );
      rethrow;
    }
  }

  /// Delete a habit from Supabase.
  Future<void> deleteHabit(String id) async {
    final rawIndex = _rawHabits.indexWhere((r) => r['id']?.toString() == id);
    if (rawIndex == -1) return;

    final removedRaw = Map<String, dynamic>.from(_rawHabits[rawIndex]);
    _rawHabits = _rawHabits.where((r) => r['id']?.toString() != id).toList();
    state = _buildProjectedState(
      selectedDate: state.selectedDate,
      isLoading: false,
    );

    try {
      NotificationService.instance.cancelHabitReminder(id);
      await _client.from('habits').delete().eq('id', id);
      final removedDates = _logsByHabit.remove(id);
      if (removedDates != null) {
        for (final dateStr in removedDates) {
          _logsByDate[dateStr]?.remove(id);
          if (_logsByDate[dateStr]?.isEmpty ?? false) {
            _logsByDate.remove(dateStr);
          }
        }
        state = _buildProjectedState(
          selectedDate: state.selectedDate,
          isLoading: false,
        );
      }
    } catch (e) {
      debugPrint('[HabitsNotifier] Error deleting habit: $e');
      final restored = List<Map<String, dynamic>>.from(_rawHabits);
      restored.insert(rawIndex.clamp(0, restored.length), removedRaw);
      _rawHabits = restored;
      state = _buildProjectedState(
        selectedDate: state.selectedDate,
        isLoading: false,
        errorMessage: 'Failed to delete habit',
      );
    }
  }
}

final habitsProvider = NotifierProvider<HabitsNotifier, HabitsState>(() {
  return HabitsNotifier();
});

/// Convenience provider returning List<HabitItem> for the To-Do selected date.
final habitsListProvider = Provider<List<HabitItem>>((ref) {
  return ref.watch(habitsProvider).habits;
});

/// Convenience provider returning List<HabitItem> applicable to local today.
final todayHabitsProvider = Provider<List<HabitItem>>((ref) {
  return ref.watch(habitsProvider).todayHabits;
});
