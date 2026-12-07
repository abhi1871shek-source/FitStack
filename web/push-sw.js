'use strict';

self.addEventListener('install', function () {
  self.skipWaiting();
});

self.addEventListener('push', function (event) {
  let payload = {};
  if (event.data) {
    try {
      payload = event.data.json();
    } catch (_) {
      payload = { body: event.data.text() };
    }
  }

  const title = payload.title || 'FitStack Habit Reminder';
  const body = payload.body || 'Time for your scheduled habit!';
  const icon = payload.icon || '/icons/Icon-192.png?v=3';
  const badge = payload.badge || '/icons/Icon-192.png?v=3';
  const tag = payload.tag || 'fitstack_habit';
  const targetUrl = (payload.data && payload.data.url) || payload.url || '/';

  event.waitUntil(
    self.registration.showNotification(title, {
      body: body,
      icon: icon,
      badge: badge,
      tag: tag,
      vibrate: [200, 100, 200],
      data: { url: targetUrl }
    })
  );
});

self.addEventListener('notificationclick', function (event) {
  event.notification.close();
  const rawUrl = (event.notification.data && event.notification.data.url) || '/';
  const targetUrl = new URL(rawUrl, self.location.origin).href;

  event.waitUntil(
    self.clients
      .matchAll({ type: 'window', includeUncontrolled: true })
      .then(function (clientList) {
        for (let i = 0; i < clientList.length; i++) {
          const client = clientList[i];
          if (client.url.startsWith(self.location.origin) && 'focus' in client) {
            return client.focus();
          }
        }
        if (self.clients.openWindow) {
          return self.clients.openWindow(targetUrl);
        }
        return undefined;
      })
  );
});
