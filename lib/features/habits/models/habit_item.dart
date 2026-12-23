/// Formats a local [DateTime] as a `YYYY-MM-DD` calendar date string without UTC conversion.
String formatLocalDateIso(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Parses a `YYYY-MM-DD` (or timestamp) string into a date-only local [DateTime].
DateTime? parseLocalDateOnly(dynamic raw) {
  if (raw == null) return null;
  if (raw is DateTime) {
    return DateTime(raw.year, raw.month, raw.day);
  }
  final str = raw.toString().trim();
  if (str.isEmpty) return null;
  final datePart = str.split('T').first.split(' ').first;
  final parts = datePart.split('-');
  if (parts.length == 3) {
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y != null && m != null && d != null) {
      return DateTime(y, m, d);
    }
  }
  final parsed = DateTime.tryParse(str)?.toLocal();
  if (parsed == null) return null;
  return DateTime(parsed.year, parsed.month, parsed.day);
}

class HabitItem {
  final String id;
  final String title;
  final String timeOfDay; // 'Morning', 'Afternoon', 'Evening'
  final String category; // 'Workout', 'Nutrition', 'Habits', 'Routine'
  final String? time; // e.g. '2:30 PM'
  final String? subtitle; // e.g. '3,000 steps' or '55 mins'
  final bool isCompleted;
  final int streakDays;
  final int? reminderMinutesBefore; // 1..180, or null
  final int? scheduledHour; // 0..23
  final int? scheduledMinute; // 0..59
  final bool isRecurring;
  final DateTime? dueDate; // Local calendar date (due date for one-time, start date for recurring)
  final DateTime? createdAt;

  const HabitItem({
    required this.id,
    required this.title,
    this.timeOfDay = 'Morning',
    required this.category,
    this.time,
    this.subtitle,
    this.isCompleted = false,
    this.streakDays = 0,
    this.reminderMinutesBefore,
    this.scheduledHour,
    this.scheduledMinute,
    this.isRecurring = true,
    this.dueDate,
    this.createdAt,
  });

  /// Effective local calendar date: [dueDate] if set, else local date of [createdAt].
  DateTime? get effectiveDate {
    if (dueDate != null) {
      return DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    }
    if (createdAt != null) {
      return DateTime(createdAt!.year, createdAt!.month, createdAt!.day);
    }
    return null;
  }

  /// Whether this habit applies on [targetDate] in local calendar time.
  bool appliesToDate(DateTime targetDate) {
    final start = effectiveDate;
    if (start == null) return true;
    final target = DateTime(targetDate.year, targetDate.month, targetDate.day);
    if (!isRecurring) {
      return target.year == start.year &&
          target.month == start.month &&
          target.day == start.day;
    }
    return !target.isBefore(start);
  }

  HabitItem copyWith({
    String? id,
    String? title,
    String? timeOfDay,
    String? category,
    String? time,
    String? subtitle,
    bool? isCompleted,
    int? streakDays,
    int? reminderMinutesBefore,
    bool clearReminderMinutesBefore = false,
    int? scheduledHour,
    int? scheduledMinute,
    bool? isRecurring,
    DateTime? dueDate,
    bool clearDueDate = false,
    DateTime? createdAt,
  }) {
    return HabitItem(
      id: id ?? this.id,
      title: title ?? this.title,
      timeOfDay: timeOfDay ?? this.timeOfDay,
      category: category ?? this.category,
      time: time ?? this.time,
      subtitle: subtitle ?? this.subtitle,
      isCompleted: isCompleted ?? this.isCompleted,
      streakDays: streakDays ?? this.streakDays,
      reminderMinutesBefore: clearReminderMinutesBefore
          ? null
          : (reminderMinutesBefore ?? this.reminderMinutesBefore),
      scheduledHour: scheduledHour ?? this.scheduledHour,
      scheduledMinute: scheduledMinute ?? this.scheduledMinute,
      isRecurring: isRecurring ?? this.isRecurring,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory HabitItem.fromMap(
    Map<String, dynamic> map, {
    bool isCompletedToday = false,
    int? computedStreakDays,
  }) {
    DateTime? parsedCreatedAt;
    if (map['created_at'] != null) {
      parsedCreatedAt = DateTime.tryParse(map['created_at'].toString())?.toLocal();
    }

    return HabitItem(
      id: map['id']?.toString() ?? '',
      title: map['title'] as String? ?? '',
      timeOfDay: map['time_of_day'] as String? ?? 'Morning',
      category: map['category'] as String? ?? 'Routine',
      time: map['scheduled_time'] as String?,
      subtitle: map['subtitle'] as String?,
      isCompleted: isCompletedToday,
      streakDays: computedStreakDays ?? 0,
      reminderMinutesBefore: map['reminder_minutes_before'] as int?,
      scheduledHour: map['scheduled_hour'] as int?,
      scheduledMinute: map['scheduled_minute'] as int?,
      isRecurring: map['is_recurring'] as bool? ?? true,
      dueDate: parseLocalDateOnly(map['due_date']),
      createdAt: parsedCreatedAt,
    );
  }

  Map<String, dynamic> toMap({required String userId}) {
    final map = <String, dynamic>{
      'user_id': userId,
      'title': title,
      'time_of_day': timeOfDay,
      'category': category,
      'scheduled_time': time,
      'subtitle': subtitle,
      'is_completed': false,
      'streak_days': streakDays,
      'reminder_minutes_before': reminderMinutesBefore,
      'scheduled_hour': scheduledHour,
      'scheduled_minute': scheduledMinute,
      'is_recurring': isRecurring,
      'due_date': dueDate != null ? formatLocalDateIso(dueDate!) : null,
    };
    if (createdAt != null) {
      map['created_at'] = createdAt!.toUtc().toIso8601String();
    }
    if (id.isNotEmpty && !id.startsWith('h_')) {
      map['id'] = id;
    }
    return map;
  }
}
