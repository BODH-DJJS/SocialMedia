importScripts("https://www.gstatic.com/firebasejs/10.12.2/firebase-app-compat.js");
importScripts("https://www.gstatic.com/firebasejs/10.12.2/firebase-messaging-compat.js");

firebase.initializeApp({
  apiKey: "AIzaSyAqeAF5IhFIpVbUR2gsJ_Pao2mIH9wIn1U",
  authDomain: "bodh-social-media.firebaseapp.com",
  projectId: "bodh-social-media",
  storageBucket: "bodh-social-media.firebasestorage.app",
  messagingSenderId: "1078219993065",
  appId: "1:1078219993065:web:5bad710b73e75457b52578"
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const title = payload.notification?.title || payload.data?.title || "BODH Social Media";
  const options = {
    body: payload.notification?.body || payload.data?.body || "",
    icon: "/SocialMedia/icons/Icon-192.png",
    data: payload.data || {}
  };
  self.registration.showNotification(title, options);
});
