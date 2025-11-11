import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'dart:convert';

class LocalNotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  // 알림 클릭 콜백 함수
  static Function(Map<String, dynamic>)? onNotificationTap;

  // 알림 채널 ID
  static const String channelId = 'afig_notifications';
  static const String channelName = 'AFIG 알림';
  static const String channelDescription = 'AFIG 앱의 주요 알림';

  // 1. 초기화
  static Future<void> initialize({
    Function(Map<String, dynamic>)? onTap,
  }) async {
    try {
      print('🔔 [로컬 알림] 초기화 시작...');

      // 콜백 함수 저장
      onNotificationTap = onTap;

      // Android 설정
      const AndroidInitializationSettings androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      // iOS 설정
      final DarwinInitializationSettings iosSettings =
          DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
        onDidReceiveLocalNotification: (id, title, body, payload) {
          print('🔔 [iOS] 로컬 알림 수신: $title - $body');
          if (payload != null && onNotificationTap != null) {
            final data = decodePayload(payload);
            onNotificationTap!(data);
          }
        },
      );

      // 전체 설정
      final InitializationSettings initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      // 플러그인 초기화
      await _notificationsPlugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          print('🔔 [알림 클릭] Payload: ${response.payload}');
          
          // 알림 클릭 시 페이로드 파싱하여 콜백 호출
          if (response.payload != null && onNotificationTap != null) {
            final data = decodePayload(response.payload!);
            print('🔔 [알림 클릭] 파싱된 데이터: $data');
            onNotificationTap!(data);
          }
        },
      );

      // Android 알림 채널 생성
      await _createAndroidNotificationChannel();

      print('✅ [로컬 알림] 초기화 완료');
    } catch (e) {
      print('❌ [로컬 알림] 초기화 실패: $e');
    }
  }

  // 2. Android 알림 채널 생성
  static Future<void> _createAndroidNotificationChannel() async {
    try {
      final AndroidNotificationChannel channel = AndroidNotificationChannel(
        channelId,
        channelName,
        description: channelDescription,
        importance: Importance.max,
        enableVibration: true,
        enableLights: true,
        sound: const RawResourceAndroidNotificationSound('notification'),
        playSound: true,
        showBadge: true,
      );

      await _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);

      print('✅ [로컬 알림] Android 채널 생성 완료');
    } catch (e) {
      print('❌ [로컬 알림] 채널 생성 실패: $e');
    }
  }

  // 3. 로컬 알림 표시
  static Future<void> showNotification({
    required String title,
    required String body,
    required Map<String, dynamic> data,
    int id = 0,
  }) async {
    try {
      print('🔔 [로컬 알림] 표시 중: $title - $body');
      print('🔍 [디버그] title: "$title"');
      print('🔍 [디버그] body: "$body"');
      print('🔍 [디버그] data: $data');
      print('🔍 [디버그] id: $id');

      // Android 알림 세부 설정
      final AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        showWhen: true,
        autoCancel: true,
        enableVibration: true,
        playSound: true,
        // 헤드업 알림(팝업) 표시 설정
        fullScreenIntent: true,
        category: AndroidNotificationCategory.message,
        visibility: NotificationVisibility.public,
        // BigText 스타일로 긴 내용도 표시
        styleInformation: BigTextStyleInformation(
          body,
          htmlFormatBigText: false,
          contentTitle: title,
          htmlFormatContentTitle: false,
        ),
        // 아이콘 설정
        icon: '@mipmap/ic_launcher',
      );

      // iOS 알림 세부 설정
      const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        sound: 'notification.mp3',
      );

      // 통합 알림 세부 설정
      final NotificationDetails notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      // 알림 표시
      await _notificationsPlugin.show(
        id,
        title,
        body,
        notificationDetails,
        payload: _encodePayload(data),
      );

      print('✅ [로컬 알림] 표시 완료');
    } catch (e) {
      print('❌ [로컬 알림] 표시 실패: $e');
      print('❌ [로컬 알림] 스택 트레이스: ${StackTrace.current}');
    }
  }

  // 4. 알림 취소
  static Future<void> cancelNotification(int id) async {
    try {
      await _notificationsPlugin.cancel(id);
      print('✅ [로컬 알림] 알림 #$id 취소 완료');
    } catch (e) {
      print('❌ [로컬 알림] 알림 취소 실패: $e');
    }
  }

  // 5. 모든 알림 취소
  static Future<void> cancelAllNotifications() async {
    try {
      await _notificationsPlugin.cancelAll();
      print('✅ [로컬 알림] 모든 알림 취소 완료');
    } catch (e) {
      print('❌ [로컬 알림] 모든 알림 취소 실패: $e');
    }
  }

  // 페이로드 인코딩 (JSON 형식)
  static String _encodePayload(Map<String, dynamic> data) {
    try {
      return jsonEncode(data);
    } catch (e) {
      print('❌ [로컬 알림] 페이로드 인코딩 실패: $e');
      return '{}';
    }
  }

  // 페이로드 디코딩 (JSON 형식)
  static Map<String, dynamic> decodePayload(String? payload) {
    if (payload == null || payload.isEmpty) return {};
    try {
      final decoded = jsonDecode(payload);
      return Map<String, dynamic>.from(decoded);
    } catch (e) {
      print('❌ [로컬 알림] 페이로드 디코딩 실패: $e');
      return {};
    }
  }
}
