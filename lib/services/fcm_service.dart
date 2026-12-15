import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:http/http.dart' as http;
import 'api_service.dart';
import 'fcm_web_stub.dart' if (dart.library.html) 'fcm_web_impl.dart';

class FcmService {
  static const String _vapidKey =
      'BEQb-ydWPVEhGh2jHImmVYMptZJXv2YC-LMnD9746zcmmDOrUnAtE4EICrGnrmfoKM7yUdQE4EldjFC8RbhZnGA';

  static const FirebaseOptions _webOptions = FirebaseOptions(
    apiKey: 'AIzaSyAqeAF5IhFIpVbUR2gsJ_Pao2mIH9wIn1U',
    authDomain: 'bodh-social-media.firebaseapp.com',
    projectId: 'bodh-social-media',
    storageBucket: 'bodh-social-media.firebasestorage.app',
    messagingSenderId: '1078219993065',
    appId: '1:1078219993065:web:5bad710b73e75457b52578',
  );

  static bool _initialized = false;
  static String? lastToken;
  static String? lastError;

  static Future<void> initialize() async {
    if (_initialized) return;
    if (kIsWeb) {
      // On Web, Firebase JS SDK is initialized directly in web/index.html
      _initialized = true;
      return;
    }
    try {
      await Firebase.initializeApp();
      _initialized = true;
    } catch (e) {
      lastError = 'Init error: $e';
      debugPrint('⚠️ [FCM Init Error]: $e');
    }
  }

  /// Requests permission, fetches the FCM token, and saves it for [userEmail].
  static Future<String?> registerTokenForUser(
    String userEmail, {
    void Function(String title, String body)? onForegroundMessage,
  }) async {
    final cleanEmail = userEmail.trim().toLowerCase();
    if (cleanEmail.isEmpty) return null;

    await initialize();
    if (!_initialized) return null;

    try {
      if (kIsWeb) {
        final token = await getWebFcmToken(_vapidKey);
        if (token != null && token.isNotEmpty) {
          lastToken = token;
          lastError = null;
          await _saveTokenToBackend(cleanEmail, token);
        }
        return token;
      }

      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        lastError = 'Permission denied';
        debugPrint('ℹ️ [FCM] Notification permission denied by user.');
        return null;
      }

      final token = kIsWeb
          ? await messaging.getToken(vapidKey: _vapidKey)
          : await messaging.getToken();

      if (token != null && token.isNotEmpty) {
        lastToken = token;
        lastError = null;
        await _saveTokenToBackend(cleanEmail, token);
      }

      messaging.onTokenRefresh.listen((newToken) {
        if (newToken.isNotEmpty) {
          _saveTokenToBackend(cleanEmail, newToken);
        }
      });

      if (onForegroundMessage != null) {
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          final title = message.notification?.title ??
              message.data['title']?.toString() ??
              'BODH Social Media';
          final body = message.notification?.body ??
              message.data['body']?.toString() ??
              '';
          onForegroundMessage(title, body);
        });
      }

      return token;
    } catch (e) {
      lastError = e.toString();
      debugPrint('⚠️ [FCM Token Error]: $e');
      return null;
    }
  }

  static Future<void> _saveTokenToBackend(String email, String token) async {
    try {
      // Save to Supabase users table (if fcm_token column exists) and/or Apps Script
      await http.post(
        Uri.parse(ApiService.scriptUrl),
        headers: {
          'Content-Type': 'text/plain;charset=utf-8',
          'Accept': 'application/json',
        },
        body: json.encode({
          'action': 'saveFcmToken',
          'email': email,
          'fcmToken': token,
        }),
      );
    } catch (e) {
      debugPrint('⚠️ [FCM Save Token Error]: $e');
    }
  }

  /// Sends a personalized Sewa push notification ("Jmjk <Name> Bhaiya/Didi...").
  static Future<void> sendTaskPush({
    required String email,
    required String name,
    required String postNo,
    required String stage,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return;
    final displayName = name.trim().isNotEmpty ? name.trim() : cleanEmail.split('@').first;
    final firstName = displayName.split(RegExp(r'\s+')).first;
    final lower = firstName.toLowerCase();
    const femaleNames = {
      'anupama', 'sweta', 'shweta', 'priya', 'monika', 'shivani', 'aaradhana',
      'sneh', 'piyusha', 'neha', 'chanchal', 'dhriti', 'pragati', 'vincy',
      'pooja', 'anjali', 'kavita', 'sunita', 'meera', 'radha', 'geeta', 'seema',
    };
    final isDidi = femaleNames.contains(lower) ||
        lower.endsWith('a') ||
        lower.endsWith('i') ||
        lower.endsWith('ee');
    final honorific = isDidi ? 'Didi' : 'Bhaiya';
    final title = 'Jmjk $firstName $honorific 🙏';
    final body = 'You got one Sewa: $postNo ($stage). Please complete it at the earliest.';

    try {
      await ApiService().postData({
        'action': 'sendFcmPush',
        'email': cleanEmail,
        'title': title,
        'body': body,
        'data': {'type': 'task', 'postNo': postNo, 'stage': stage},
      });
    } catch (e) {
      debugPrint('⚠️ [FCM Task Push Error]: $e');
    }
  }
}
