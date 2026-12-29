import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../network/api_client.dart';

/// خدمة إشعارات Firebase (FCM) والإشعارات المحلية (الأذان والأذكار)
class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();
  bool _firebaseReady = false;
  String? _currentToken;

  String? get currentToken => _currentToken;
  bool get isFirebaseReady => _firebaseReady;

  static const _generalChannel = AndroidNotificationChannel(
    'basaer_general',
    'إشعارات بصائر',
    description: 'ردود الشيخ على الأسئلة والخطب والدروس الجديدة',
    importance: Importance.high,
  );

  static const _prayerChannel = AndroidNotificationChannel(
    'basaer_prayers',
    'مواقيت الصلاة والأذكار',
    description: 'تنبيهات أوقات الصلاة وأذكار الصباح والمساء',
    importance: Importance.high,
  );

  Future<void> init(ApiClient apiClient) async {
    if (kIsWeb) return;
    await _initLocalNotifications();
    await _initFirebase(apiClient);
  }

  Future<void> _initLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    await _local.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
    );

    final androidPlugin =
        _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_generalChannel);
    await androidPlugin?.createNotificationChannel(_prayerChannel);
  }

  Future<void> _initFirebase(ApiClient apiClient) async {
    try {
      await Firebase.initializeApp();
      _firebaseReady = true;

      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);

      // اشتراك تلقائي في قناة الجديد العام لمنصة بصائر
      await messaging.subscribeToTopic('basaer_all');

      _currentToken = await messaging.getToken();
      if (_currentToken != null) {
        await registerTokenWithBackend(apiClient, _currentToken!);
      }

      messaging.onTokenRefresh.listen((newToken) {
        _currentToken = newToken;
        registerTokenWithBackend(apiClient, newToken);
      });

      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        final notif = message.notification;
        if (notif != null) {
          showLocalNotification(
            id: message.hashCode,
            title: notif.title ?? 'بصائر',
            body: notif.body ?? '',
          );
        }
      });
    } catch (e) {
      // في حال عدم إضافة google-services.json / GoogleService-Info.plist بعد، يعمل التطبيق بسلاسة
      debugPrint('Firebase init skipped (add google-services.json to activate): $e');
    }
  }

  Future<void> registerTokenWithBackend(ApiClient apiClient, [String? token]) async {
    final t = token ?? _currentToken;
    if (t == null || t.isEmpty) return;
    try {
      await apiClient.post(
        '/devices/token',
        data: {
          'token': t,
          'platform': Platform.isIOS ? 'ios' : 'android',
          'app_version': '1.0.0',
        },
      );
    } catch (_) {
      // تجاهل صامت لو السيرفر غير متاح حاليًا
    }
  }

  Future<void> showLocalNotification({
    required int id,
    required String title,
    required String body,
    bool isPrayer = false,
  }) async {
    final channel = isPrayer ? _prayerChannel : _generalChannel;
    await _local.show(
      id,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
    );
  }
}
