class PushConfig {
  PushConfig._();

  /// VAPID Public Key for Web Push (safe for client use).
  /// Private key and VAPID_SUBJECT stay strictly in Supabase Edge Function secrets.
  static const String vapidPublicKey =
      'BE82CBm7lq58EBSdFpPSKhcCIrFqNJMYTEG8TX8kQJKocV6rDuodUyC8-3m9thzTnlTcpCUKPZI5Im5sR4LWKlw';

  /// Suppresses client-side setTimeout fallback when an active Web Push subscription exists.
  static const bool serverPushEnabled = true;
}
