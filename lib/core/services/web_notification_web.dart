// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:convert';
import 'dart:html' as html;
import 'dart:js_util' as js_util;
import '../../features/habits/models/habit_item.dart';

dynamic get _jsNotifications =>
    js_util.getProperty(html.window, 'fitStackNotifications');

Future<bool> requestWebPermission() async {
  try {
    final jsObj = _jsNotifications;
    if (jsObj != null) {
      final res = await js_util.promiseToFuture(
        js_util.callMethod(jsObj, 'requestPermission', []),
      );
      return res.toString() == 'granted';
    }
  } catch (_) {}

  try {
    final perm = await html.Notification.requestPermission();
    return perm == 'granted';
  } catch (_) {
    return false;
  }
}

String getWebPermissionState() {
  try {
    final jsObj = _jsNotifications;
    if (jsObj != null) {
      return js_util.callMethod(jsObj, 'getPermissionState', []).toString();
    }
  } catch (_) {}
  try {
    return html.Notification.permission ?? 'unsupported';
  } catch (_) {
    return 'unsupported';
  }
}

void scheduleWebReminder(HabitItem habit, int triggerTimestampMs) {
  try {
    final jsObj = _jsNotifications;
    if (jsObj != null) {
      final int offset = habit.reminderMinutesBefore ?? 10;
      final String unitLabel = offset == 1 ? 'minute' : 'minutes';
      final String timeSuffix = (habit.time != null && habit.time!.isNotEmpty)
          ? ' · ${habit.time}'
          : '';
      final bodyText = 'Starts in $offset $unitLabel$timeSuffix';
      js_util.callMethod(jsObj, 'scheduleReminder', [
        habit.id,
        habit.title,
        bodyText,
        triggerTimestampMs,
      ]);
    }
  } catch (_) {}
}

void cancelWebReminder(String habitId) {
  try {
    final jsObj = _jsNotifications;
    if (jsObj != null) {
      js_util.callMethod(jsObj, 'cancelReminder', [habitId]);
    }
  } catch (_) {}
}

void showWebNotification(String title, String body, String tag) {
  try {
    final jsObj = _jsNotifications;
    if (jsObj != null) {
      js_util.callMethod(jsObj, 'showNotification', [title, body, tag, null]);
    }
  } catch (_) {}
}

bool isWebPushSupported() {
  try {
    final jsObj = _jsNotifications;
    if (jsObj != null) {
      return js_util.callMethod(jsObj, 'isPushSupported', []) == true;
    }
  } catch (_) {}
  return false;
}

bool isWebIos() {
  try {
    final jsObj = _jsNotifications;
    if (jsObj != null) {
      return js_util.callMethod(jsObj, 'isIos', []) == true;
    }
  } catch (_) {}
  return false;
}

bool isWebStandalonePwa() {
  try {
    final jsObj = _jsNotifications;
    if (jsObj != null) {
      return js_util.callMethod(jsObj, 'isStandalonePwa', []) == true;
    }
  } catch (_) {}
  return false;
}

String getWebTimezone() {
  try {
    final jsObj = _jsNotifications;
    if (jsObj != null) {
      final tz = js_util.callMethod(jsObj, 'getTimezone', [])?.toString();
      if (tz != null && tz.trim().isNotEmpty) {
        return tz.trim();
      }
    }
  } catch (_) {}
  return 'Asia/Kolkata';
}

Future<Map<String, dynamic>> subscribeWebPush(String vapidPublicKey) async {
  try {
    final jsObj = _jsNotifications;
    if (jsObj == null) {
      return {'status': 'unsupported', 'permission': 'unsupported'};
    }
    final raw = await js_util.promiseToFuture(
      js_util.callMethod(jsObj, 'subscribePush', [vapidPublicKey]),
    );
    if (raw == null || raw.toString().isEmpty) {
      return {'status': 'error', 'message': 'Empty response from subscribePush'};
    }
    final decoded = jsonDecode(raw.toString());
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return Map<String, dynamic>.from(decoded as Map);
  } catch (e) {
    return {
      'status': 'error',
      'permission': getWebPermissionState(),
      'message': e.toString(),
    };
  }
}

Future<Map<String, dynamic>?> getExistingWebPushSubscription() async {
  try {
    final jsObj = _jsNotifications;
    if (jsObj == null) return null;
    final raw = await js_util.promiseToFuture(
      js_util.callMethod(jsObj, 'getExistingPushSubscription', []),
    );
    if (raw == null || raw.toString().isEmpty) return null;
    final decoded = jsonDecode(raw.toString());
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return Map<String, dynamic>.from(decoded as Map);
  } catch (_) {
    return null;
  }
}

Future<String?> unsubscribeWebPush() async {
  try {
    final jsObj = _jsNotifications;
    if (jsObj == null) return null;
    final raw = await js_util.promiseToFuture(
      js_util.callMethod(jsObj, 'unsubscribePush', []),
    );
    final endpoint = raw?.toString();
    if (endpoint == null || endpoint.isEmpty) return null;
    return endpoint;
  } catch (_) {
    return null;
  }
}

Future<bool> hasActivePushSubscription() async {
  final sub = await getExistingWebPushSubscription();
  return sub != null && (sub['endpoint']?.toString().isNotEmpty ?? false);
}

Future<void> ensureWebPushWorkerRegistered() async {
  try {
    final jsObj = _jsNotifications;
    if (jsObj == null) return;
    await js_util.promiseToFuture(
      js_util.callMethod(jsObj, 'registerPushServiceWorker', []),
    );
  } catch (_) {}
}
