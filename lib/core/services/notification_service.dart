import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../config/push_config.dart';
import '../../features/habits/models/habit_item.dart';
import 'web_notification_helper.dart' as web_helper;

class NotificationService {
  NotificationService._internal();
  static final NotificationService instance = NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  bool _hasPromptedPermission = false;
  bool get hasPromptedPermission => _hasPromptedPermission;

  /// Initialize local notification plugin and timezone database.
  Future<void> init() async {
    if (_isInitialized) return;

    if (kIsWeb) {
      _isInitialized = true;
      debugPrint('[NotificationService] Initialized for Flutter Web PWA.');
      return;
    }

    try {
      tz.initializeTimeZones();

      const AndroidInitializationSettings androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      const DarwinInitializationSettings darwinSettings =
          DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const InitializationSettings initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );

      await _notificationsPlugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          debugPrint(
            '[NotificationService] Notification tapped: ${response.payload}',
          );
        },
      );

      _isInitialized = true;
      debugPrint('[NotificationService] Initialized successfully.');
    } catch (e) {
      debugPrint('[NotificationService] Initialization error: $e');
    }
  }

  /// Explicitly requests notification permission from the user.
  Future<bool> requestPermission(BuildContext context) async {
    _hasPromptedPermission = true;

    if (kIsWeb) {
      final granted = await web_helper.requestWebPermission();
      if (!granted && context.mounted) {
        final permState = web_helper.getWebPermissionState();
        if (permState == 'denied') {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Notifications are blocked by your browser settings.'),
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
      return granted;
    }

    try {
      final androidPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        final bool? granted =
            await androidPlugin.requestNotificationsPermission();
        return granted ?? false;
      }

      final iosPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();
      if (iosPlugin != null) {
        final bool? granted = await iosPlugin.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
    } catch (e) {
      debugPrint('[NotificationService] Permission request error: $e');
    }

    return false;
  }

  /// Schedules a recurring daily notification at (habit time - offset).
  Future<void> scheduleHabitReminder(HabitItem habit) async {
    await cancelHabitReminder(habit.id);

    final offset = habit.reminderMinutesBefore;
    final hour = habit.scheduledHour;
    final minute = habit.scheduledMinute;

    if (offset == null || offset <= 0 || hour == null || minute == null) {
      return;
    }

    // 1. Calculate exact reminder time: habit time minus offset
    final int totalHabitMinutes = (hour * 60) + minute;
    int totalReminderMinutes = totalHabitMinutes - offset;

    // Handle midnight wrap-around (e.g. 12:02 AM - 5 min -> 11:57 PM previous day)
    final bool wrappedToPrevDay = totalReminderMinutes < 0;
    if (wrappedToPrevDay) {
      totalReminderMinutes += 24 * 60;
    }

    final int reminderHour = (totalReminderMinutes ~/ 60) % 24;
    final int reminderMinute = totalReminderMinutes % 60;
    final DateTime? startDay = habit.effectiveDate;

    if (kIsWeb) {
      if (PushConfig.serverPushEnabled &&
          await web_helper.hasActivePushSubscription()) {
        debugPrint(
          '[NotificationService Web] Skipping setTimeout fallback for "${habit.title}" because server push is active.',
        );
        return;
      }

      final now = DateTime.now();
      DateTime scheduledDate;
      if (startDay != null) {
        final adjustedStartDay = wrappedToPrevDay
            ? startDay.subtract(const Duration(days: 1))
            : startDay;
        final earliestReminder = DateTime(
          adjustedStartDay.year,
          adjustedStartDay.month,
          adjustedStartDay.day,
          reminderHour,
          reminderMinute,
        );
        if (!habit.isRecurring) {
          if (earliestReminder.isBefore(now)) return;
          scheduledDate = earliestReminder;
        } else {
          var nextDaily = DateTime(
            now.year,
            now.month,
            now.day,
            reminderHour,
            reminderMinute,
          );
          if (nextDaily.isBefore(now)) {
            nextDaily = nextDaily.add(const Duration(days: 1));
          }
          scheduledDate = earliestReminder.isAfter(nextDaily)
              ? earliestReminder
              : nextDaily;
        }
      } else {
        scheduledDate = DateTime(
          now.year,
          now.month,
          now.day,
          reminderHour,
          reminderMinute,
        );
        if (scheduledDate.isBefore(now)) {
          scheduledDate = scheduledDate.add(const Duration(days: 1));
        }
      }

      // Browser setTimeout clamps delays > 2^31-1 ms (~24.8 days).
      if (scheduledDate.difference(now).inMilliseconds > 2147483647) {
        return;
      }

      web_helper.scheduleWebReminder(habit, scheduledDate.millisecondsSinceEpoch);
      debugPrint(
        '[NotificationService Web] Scheduled reminder for "${habit.title}" '
        'at $reminderHour:${reminderMinute.toString().padLeft(2, '0')} '
        '(${scheduledDate.difference(now).inSeconds}s from now)',
      );
      return;
    }

    try {
      // 2. Resolve local timezone DateTime
      final now = tz.TZDateTime.now(tz.local);
      var scheduledDate = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        reminderHour,
        reminderMinute,
      );

      // If scheduled time has already passed today, advance to tomorrow
      if (scheduledDate.isBefore(now)) {
        scheduledDate = scheduledDate.add(const Duration(days: 1));
      }

      if (startDay != null) {
        final adjustedStartDay = wrappedToPrevDay
            ? startDay.subtract(const Duration(days: 1))
            : startDay;
        final earliestReminder = tz.TZDateTime(
          tz.local,
          adjustedStartDay.year,
          adjustedStartDay.month,
          adjustedStartDay.day,
          reminderHour,
          reminderMinute,
        );
        if (!habit.isRecurring && earliestReminder.isBefore(now)) {
          return;
        }
        if (earliestReminder.isAfter(scheduledDate)) {
          scheduledDate = earliestReminder;
        }
      }

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        'fitstack_habit_reminders',
        'Habit Reminders',
        channelDescription: 'Notifications for scheduled daily habits and routines',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      );

      const DarwinNotificationDetails darwinDetails =
          DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const NotificationDetails notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
      );

      final String unitLabel = offset == 1 ? 'minute' : 'minutes';
      final String timeSuffix = (habit.time != null && habit.time!.isNotEmpty)
          ? ' · ${habit.time}'
          : '';
      await _notificationsPlugin.zonedSchedule(
        _notificationId(habit.id),
        habit.title,
        'Starts in $offset $unitLabel$timeSuffix',
        scheduledDate,
        notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents:
            habit.isRecurring ? DateTimeComponents.time : null,
        payload: habit.id,
      );

      debugPrint(
        '[NotificationService] Scheduled reminder for "${habit.title}" '
        'at $reminderHour:${reminderMinute.toString().padLeft(2, '0')} '
        '($offset min before ${habit.time})',
      );
    } catch (e) {
      debugPrint('[NotificationService] Error scheduling habit reminder: $e');
    }
  }

  /// Cancels an existing habit reminder.
  Future<void> cancelHabitReminder(String habitId) async {
    if (kIsWeb) {
      web_helper.cancelWebReminder(habitId);
      return;
    }

    try {
      await _notificationsPlugin.cancel(_notificationId(habitId));
      debugPrint('[NotificationService] Cancelled reminder for: $habitId');
    } catch (e) {
      debugPrint('[NotificationService] Error cancelling reminder: $e');
    }
  }

  /// Converts a habit string ID into a consistent 32-bit positive integer notification ID.
  int _notificationId(String habitId) {
    return habitId.hashCode & 0x7fffffff;
  }
}
