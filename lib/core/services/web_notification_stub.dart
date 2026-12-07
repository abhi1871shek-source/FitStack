import '../../features/habits/models/habit_item.dart';

Future<bool> requestWebPermission() async => false;
String getWebPermissionState() => 'unsupported';
void scheduleWebReminder(HabitItem habit, int triggerTimestampMs) {}
void cancelWebReminder(String habitId) {}
void showWebNotification(String title, String body, String tag) {}

bool isWebPushSupported() => false;
bool isWebIos() => false;
bool isWebStandalonePwa() => false;
String getWebTimezone() => 'Asia/Kolkata';

Future<Map<String, dynamic>> subscribeWebPush(String vapidPublicKey) async => {
      'status': 'unsupported',
      'permission': 'unsupported',
    };

Future<Map<String, dynamic>?> getExistingWebPushSubscription() async => null;

Future<String?> unsubscribeWebPush() async => null;

Future<bool> hasActivePushSubscription() async => false;
Future<void> ensureWebPushWorkerRegistered() async {}
