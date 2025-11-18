import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';
import 'dart:convert';
// import 'dart:typed_data';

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
          // 알림 클릭 시 페이로드 파싱하여 콜백 호출
          if (response.payload != null && onNotificationTap != null) {
            final data = decodePayload(response.payload!);
            onNotificationTap!(data);
          }
        },
      );

      // Android 알림 채널 생성
      await _createAndroidNotificationChannel();

      // Android 13+ 런타임 알림 권한 요청
      await _requestNotificationPermission();
    } catch (e) {
      print('❌ [로컬 알림] 초기화 실패: $e');
    }
  }

  // Android 13+ 런타임 알림 권한 요청
  static Future<void> _requestNotificationPermission() async {
    try {
      final androidPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      
      if (androidPlugin != null) {
        final granted = await androidPlugin.areNotificationsEnabled();
        
        if (granted == false) {
          await androidPlugin.requestNotificationsPermission();
        }
      }
    } catch (e) {
      print('❌ [알림 권한] 권한 확인/요청 실패: $e');
    }
  }

  // 2. Android 알림 채널 생성
  static Future<void> _createAndroidNotificationChannel() async {
    try {
      final androidPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      if (androidPlugin == null) {
        return;
      }

      // 새 채널 생성
      final AndroidNotificationChannel channel = AndroidNotificationChannel(
        channelId,
        channelName,
        description: channelDescription,
        importance: Importance.max, // 최대 중요도
        enableVibration: true,
        enableLights: true,
        ledColor: const Color.fromARGB(255, 255, 0, 0),
        // vibrationPattern: Int64List.fromList([0, 500, 200, 500]), // 진동 패턴
        showBadge: true,
        playSound: true,
      );

      await androidPlugin.createNotificationChannel(channel);
    } catch (e) {
      print('❌ [알림 채널] 생성 실패: $e');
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
      // Android 권한 확인
      final androidPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      
      if (androidPlugin != null) {
        final granted = await androidPlugin.areNotificationsEnabled();
        
        if (granted == false) {
          return;
        }

        // 채널 상태 재확인
        final channels = await androidPlugin.getNotificationChannels();
        final channelExists = channels?.any((ch) => ch.id == channelId) ?? false;
        
        if (!channelExists) {
          await _createAndroidNotificationChannel();
        }
      }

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
        // 추가: 타임스탬프
        when: DateTime.now().millisecondsSinceEpoch,
        usesChronometer: false,
        // 추가: 그룹화 방지
        groupKey: null,
        setAsGroupSummary: false,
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
    } catch (e) {
      print('❌ [로컬 알림] 표시 실패: $e');
    }
  }

  // 4. 알림 취소
  static Future<void> cancelNotification(int id) async {
    try {
      await _notificationsPlugin.cancel(id);
    } catch (e) {
      print('❌ [로컬 알림] 알림 취소 실패: $e');
    }
  }

  // 5. 모든 알림 취소
  static Future<void> cancelAllNotifications() async {
    try {
      await _notificationsPlugin.cancelAll();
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
