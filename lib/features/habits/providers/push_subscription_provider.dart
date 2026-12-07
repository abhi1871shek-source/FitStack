import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/push_config.dart';
import '../../../core/services/web_notification_helper.dart' as web_helper;
import '../../auth/providers/auth_provider.dart';

class PushSubscriptionState {
  final bool isSupported;
  final bool isSubscribed;
  final bool isLoading;
  final String permissionState;
  final bool isIos;
  final bool isStandalonePwa;
  final String timezone;
  final String? activeEndpoint;
  final String? errorMessage;

  const PushSubscriptionState({
    this.isSupported = false,
    this.isSubscribed = false,
    this.isLoading = false,
    this.permissionState = 'unsupported',
    this.isIos = false,
    this.isStandalonePwa = false,
    this.timezone = 'Asia/Kolkata',
    this.activeEndpoint,
    this.errorMessage,
  });

  PushSubscriptionState copyWith({
    bool? isSupported,
    bool? isSubscribed,
    bool? isLoading,
    String? permissionState,
    bool? isIos,
    bool? isStandalonePwa,
    String? timezone,
    String? activeEndpoint,
    bool clearEndpoint = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PushSubscriptionState(
      isSupported: isSupported ?? this.isSupported,
      isSubscribed: isSubscribed ?? this.isSubscribed,
      isLoading: isLoading ?? this.isLoading,
      permissionState: permissionState ?? this.permissionState,
      isIos: isIos ?? this.isIos,
      isStandalonePwa: isStandalonePwa ?? this.isStandalonePwa,
      timezone: timezone ?? this.timezone,
      activeEndpoint:
          clearEndpoint ? null : (activeEndpoint ?? this.activeEndpoint),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class PushSubscriptionNotifier extends Notifier<PushSubscriptionState> {
  SupabaseClient get _client => Supabase.instance.client;
  bool _authListenerRegistered = false;

  bool get _isDemoMode {
    final supaUserId = _client.auth.currentUser?.id;
    String? authUserId;
    try {
      authUserId = ref.read(authProvider)?.id;
    } catch (_) {}
    return supaUserId == 'demo_user_123' ||
        authUserId == 'demo_user_123' ||
        (kIsWeb && Uri.base.toString().contains('demo=true'));
  }

  PushSubscriptionState _readBrowserCapabilities() {
    if (!kIsWeb) {
      return const PushSubscriptionState(
        isSupported: false,
        permissionState: 'unsupported',
        isIos: false,
        isStandalonePwa: false,
        timezone: 'Asia/Kolkata',
      );
    }

    return PushSubscriptionState(
      isSupported: web_helper.isWebPushSupported(),
      permissionState: web_helper.getWebPermissionState(),
      isIos: web_helper.isWebIos(),
      isStandalonePwa: web_helper.isWebStandalonePwa(),
      timezone: web_helper.getWebTimezone(),
      isSubscribed: stateOrNull?.isSubscribed ?? false,
      isLoading: stateOrNull?.isLoading ?? false,
      activeEndpoint: stateOrNull?.activeEndpoint,
      errorMessage: stateOrNull?.errorMessage,
    );
  }

  @override
  PushSubscriptionState build() {
    if (!_authListenerRegistered) {
      _authListenerRegistered = true;
      _client.auth.onAuthStateChange.listen((data) {
        if (data.session != null) {
          syncExistingSubscription();
        } else {
          final caps = _readBrowserCapabilities();
          state = caps.copyWith(
            isSubscribed: false,
            isLoading: false,
            clearEndpoint: true,
            clearError: true,
          );
        }
      });
    }

    Future.microtask(() => syncExistingSubscription());

    if (!kIsWeb) {
      return const PushSubscriptionState();
    }

    return PushSubscriptionState(
      isSupported: web_helper.isWebPushSupported(),
      permissionState: web_helper.getWebPermissionState(),
      isIos: web_helper.isWebIos(),
      isStandalonePwa: web_helper.isWebStandalonePwa(),
      timezone: web_helper.getWebTimezone(),
    );
  }

  /// Checks if the browser already holds a PushManager subscription and upserts it after login.
  Future<void> syncExistingSubscription() async {
    final caps = _readBrowserCapabilities();

    if (!kIsWeb || _isDemoMode) {
      state = caps.copyWith(
        isSubscribed: false,
        isLoading: false,
        clearEndpoint: true,
        clearError: true,
      );
      return;
    }

    final user = _client.auth.currentUser;
    if (user == null) {
      state = caps.copyWith(
        isSubscribed: false,
        isLoading: false,
        clearEndpoint: true,
      );
      return;
    }

    state = caps.copyWith(isLoading: true, clearError: true);

    try {
      await web_helper.ensureWebPushWorkerRegistered();
      final existing = await web_helper.getExistingWebPushSubscription();
      if (existing == null ||
          (existing['endpoint']?.toString().isEmpty ?? true)) {
        state = _readBrowserCapabilities().copyWith(
          isSubscribed: false,
          isLoading: false,
          clearEndpoint: true,
        );
        return;
      }

      await _upsertSubscriptionRow(userId: user.id, payload: existing);

      state = _readBrowserCapabilities().copyWith(
        isSubscribed: true,
        isLoading: false,
        activeEndpoint: existing['endpoint']?.toString(),
        timezone: (existing['timezone']?.toString().isNotEmpty ?? false)
            ? existing['timezone'].toString()
            : web_helper.getWebTimezone(),
        clearError: true,
      );
    } catch (e) {
      debugPrint('[PushSubscriptionNotifier] Sync error: $e');
      state = _readBrowserCapabilities().copyWith(
        isLoading: false,
        errorMessage: 'Failed to sync push subscription.',
      );
    }
  }

  Future<void> _upsertSubscriptionRow({
    required String userId,
    required Map<String, dynamic> payload,
  }) async {
    final tz = (payload['timezone']?.toString().trim().isNotEmpty ?? false)
        ? payload['timezone'].toString().trim()
        : 'Asia/Kolkata';

    await _client.from('push_subscriptions').upsert(
      {
        'user_id': userId,
        'endpoint': payload['endpoint'],
        'p256dh': payload['p256dh'],
        'auth': payload['auth'],
        'user_agent': payload['user_agent'] ?? '',
        'timezone': tz,
        'last_seen_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'endpoint',
    );
  }

  /// Requests permission, subscribes via PushManager, and stores the row in Supabase.
  Future<bool> enablePushReminders() async {
    if (!kIsWeb) {
      state = state.copyWith(
        errorMessage: 'Web Push is only available in the browser.',
      );
      return false;
    }

    if (_isDemoMode) {
      state = state.copyWith(
        errorMessage: 'Push reminders are disabled in Demo Mode.',
      );
      return false;
    }

    final user = _client.auth.currentUser;
    if (user == null) {
      state = state.copyWith(
        errorMessage: 'Please log in to enable habit push reminders.',
      );
      return false;
    }

    state = _readBrowserCapabilities().copyWith(
      isLoading: true,
      clearError: true,
    );

    try {
      final result =
          await web_helper.subscribeWebPush(PushConfig.vapidPublicKey);
      final status = result['status']?.toString() ?? 'error';

      if (status == 'ok' && result['subscription'] is Map) {
        final subMap =
            Map<String, dynamic>.from(result['subscription'] as Map);
        await _upsertSubscriptionRow(userId: user.id, payload: subMap);

        state = _readBrowserCapabilities().copyWith(
          isSubscribed: true,
          isLoading: false,
          activeEndpoint: subMap['endpoint']?.toString(),
          timezone: (subMap['timezone']?.toString().isNotEmpty ?? false)
              ? subMap['timezone'].toString()
              : web_helper.getWebTimezone(),
          clearError: true,
        );
        return true;
      }

      String msg;
      if (status == 'denied') {
        msg =
            'Notifications are blocked by your browser. Allow notifications in site settings and try again.';
      } else if (status == 'unsupported') {
        msg = (web_helper.isWebIos() && !web_helper.isWebStandalonePwa())
            ? 'On iOS 16.4+, add FitStack to your Home Screen first to enable push reminders.'
            : 'Push notifications are not supported on this browser.';
      } else {
        msg = result['message']?.toString() ??
            'Could not subscribe to push notifications.';
      }

      state = _readBrowserCapabilities().copyWith(
        isSubscribed: false,
        isLoading: false,
        clearEndpoint: true,
        errorMessage: msg,
      );
      return false;
    } catch (e) {
      debugPrint('[PushSubscriptionNotifier] Enable error: $e');
      state = _readBrowserCapabilities().copyWith(
        isSubscribed: false,
        isLoading: false,
        clearEndpoint: true,
        errorMessage: 'Failed to enable push reminders: $e',
      );
      return false;
    }
  }

  /// Unsubscribes this browser and removes its row from push_subscriptions.
  Future<bool> disablePushReminders() async {
    if (!kIsWeb || _isDemoMode) {
      state = _readBrowserCapabilities().copyWith(
        isSubscribed: false,
        isLoading: false,
        clearEndpoint: true,
        clearError: true,
      );
      return true;
    }

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      String? endpoint = state.activeEndpoint;
      if (endpoint == null || endpoint.isEmpty) {
        final existing = await web_helper.getExistingWebPushSubscription();
        endpoint = existing?['endpoint']?.toString();
      }

      final unsubscribedEndpoint = await web_helper.unsubscribeWebPush();
      if (unsubscribedEndpoint != null && unsubscribedEndpoint.isNotEmpty) {
        endpoint = unsubscribedEndpoint;
      }

      final user = _client.auth.currentUser;
      if (user != null && endpoint != null && endpoint.isNotEmpty) {
        await _client
            .from('push_subscriptions')
            .delete()
            .eq('endpoint', endpoint)
            .eq('user_id', user.id);
      }

      state = _readBrowserCapabilities().copyWith(
        isSubscribed: false,
        isLoading: false,
        clearEndpoint: true,
        clearError: true,
      );
      return true;
    } catch (e) {
      debugPrint('[PushSubscriptionNotifier] Disable error: $e');
      state = _readBrowserCapabilities().copyWith(
        isLoading: false,
        errorMessage: 'Failed to disable push reminders: $e',
      );
      return false;
    }
  }

  /// Removes this device's push_subscriptions row before Supabase signOut clears the JWT.
  Future<void> cleanupOnLogout() async {
    if (!kIsWeb || _isDemoMode) return;

    final user = _client.auth.currentUser;
    if (user == null) return;

    try {
      String? endpoint = state.activeEndpoint;
      if (endpoint == null || endpoint.isEmpty) {
        final existing = await web_helper.getExistingWebPushSubscription();
        endpoint = existing?['endpoint']?.toString();
      }

      final unsubscribedEndpoint = await web_helper.unsubscribeWebPush();
      if (unsubscribedEndpoint != null && unsubscribedEndpoint.isNotEmpty) {
        endpoint = unsubscribedEndpoint;
      }

      if (endpoint != null && endpoint.isNotEmpty) {
        await _client
            .from('push_subscriptions')
            .delete()
            .eq('endpoint', endpoint)
            .eq('user_id', user.id);
      }

      state = _readBrowserCapabilities().copyWith(
        isSubscribed: false,
        isLoading: false,
        clearEndpoint: true,
        clearError: true,
      );
    } catch (e) {
      debugPrint('[PushSubscriptionNotifier] Logout cleanup error: $e');
    }
  }
}

final pushSubscriptionProvider =
    NotifierProvider<PushSubscriptionNotifier, PushSubscriptionState>(
  PushSubscriptionNotifier.new,
);
