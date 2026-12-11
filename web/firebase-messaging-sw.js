// Background push handler (web). Values match lib/push.dart.
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-messaging-compat.js');
firebase.initializeApp({
  apiKey: 'AIzaSyBCW57Wj_VcsYOXSwlQ9P_-3edfvNQOr0E',
  authDomain: 'masar-6fc50.firebaseapp.com',
  projectId: 'masar-6fc50',
  storageBucket: 'masar-6fc50.firebasestorage.app',
  messagingSenderId: '524192196910',
  appId: '1:524192196910:web:0d9dcdb14dd4f86adab2bf',
});
const messaging = firebase.messaging();
messaging.onBackgroundMessage((p) => {
  const n = p.notification || {};
  self.registration.showNotification(n.title || 'مسار', {
    body: n.body || '', icon: 'icons/Icon-192.png', dir: 'rtl', lang: 'ar',
  });
});
