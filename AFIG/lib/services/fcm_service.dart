import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../utils/storage.dart';
// import '../utils/local_notification_service.dart';
// import '../post_detail_page.dart';
// import '../chat_room_page.dart';

const String baseUrl = 'http://lcsvictory.cloud:5250';

class FCMService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final Dio _dio = Dio();
  static GlobalKey<NavigatorState>? navigatorKey;

  // 백그라운드 메시지 핸들러 (Top-level 함수에서 호출됨)
  static Future<void> handleBackgroundMessage(RemoteMessage message) async {
    print('📩 [백그라운드] 메시지 수신: ${message.notification?.title}');
    print('📩 [백그라운드] 데이터: ${message.data}');
    
    // 🚨 force_logout 타입은 main.dart의 백그라운드 핸들러에서 먼저 처리됨
    if (message.data['type'] == 'force_logout') {
      print('🚨 [FCM] force_logout 메시지 - 이미 처리됨');
      return;
    }
  }
  
  // 🚨 강제 로그아웃 처리 (다른 기기에서 로그인 시)
  static Future<void> handleForceLogout(String reason) async {
    print('🚨 [FCM] 강제 로그아웃 처리 시작...');
    print('🚨 [FCM] 사유: $reason');
    
    try {
      // 1. 로컬 저장소의 모든 토큰 및 로그인 정보 삭제
      await secureStorage.delete(key: accessTokenKey);
      await secureStorage.delete(key: refreshTokenKey);
      await secureStorage.delete(key: studentNumberKey);
      await secureStorage.delete(key: savedUsernameKey);
      await secureStorage.delete(key: savedPasswordKey);
      await secureStorage.delete(key: 'fcm_token');
      
      print('✅ [FCM] 모든 토큰 및 로그인 정보 삭제 완료');
      
      // 2. 로그인 화면으로 이동 (navigatorKey 사용)
      if (navigatorKey?.currentState != null) {
        // 다이얼로그 표시 후 로그인 화면 이동
        final context = navigatorKey!.currentContext;
        if (context != null) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              title: const Text('세션 종료'),
              content: Text(reason),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    navigatorKey!.currentState!.pushNamedAndRemoveUntil(
                      '/login',
                      (route) => false,
                    );
                  },
                  child: const Text('확인'),
                ),
              ],
            ),
          );
        } else {
          // context가 없으면 바로 로그인 화면으로
          navigatorKey!.currentState!.pushNamedAndRemoveUntil(
            '/login',
            (route) => false,
          );
        }
      } else {
        print('⚠️ [FCM] NavigatorKey가 없음 - 앱 재시작 시 로그인 화면으로 이동됨');
      }
    } catch (e) {
      print('❌ [FCM] 강제 로그아웃 처리 실패: $e');
    }
  }

  // 1. FCM 초기화 및 권한 요청
  static Future<void> initialize() async {
    try {
      print('🔧 [FCM] 초기화 시작...');

      // iOS 권한 요청
      NotificationSettings settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        print('✅ [FCM] 알림 권한 허용됨');

        // FCM 토큰 발급
        String? token = await _messaging.getToken();
        if (token != null) {
          print('📱 [FCM] 토큰 발급: ${token.substring(0, 50)}...');
          await registerToken(token);
        } else {
          print('❌ [FCM] 토큰 발급 실패');
        }

        // 토큰 갱신 감지
        _messaging.onTokenRefresh.listen((newToken) {
          print('🔄 [FCM] 토큰 갱신됨: ${newToken.substring(0, 50)}...');
          registerToken(newToken);
        });

        // ⚠️ 주의: 리스너는 main()에서 이미 등록되었으므로 여기서는 등록하지 않음
        // LocalNotificationService도 main()에서 초기화되었으므로 재초기화 불필요

        print('✅ [FCM] 초기화 완료 (토큰 관리만)');
      } else if (settings.authorizationStatus == AuthorizationStatus.provisional) {
        print('⚠️ [FCM] 알림 권한 임시 허용됨 (iOS)');
      } else {
        print('❌ [FCM] 알림 권한 거부됨');
      }
    } catch (e) {
      print('❌ [FCM] 초기화 실패: $e');
    }
  }

  // 2. FCM 토큰 서버 등록 (POST /fcm/register)
  static Future<void> registerToken(String token) async {
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) {
        print('⚠️ [FCM] Access Token 없음 - 토큰 등록 스킵');
        return;
      }

      print('📤 [FCM] 토큰 등록 시작...');
      print('📤 [FCM] Device Token (앞 50자): ${token.substring(0, 50)}...');

      final response = await _dio.post(
        '$baseUrl/fcm/register',
        data: {
          'device_token': token,
          'device_type': 'android',
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json',
          },
        ),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        print('✅ [FCM] 토큰 등록 성공');
        print('✅ [FCM] 서버 응답: ${response.data}');
        // 로컬에 저장 (나중에 로그아웃 시 사용)
        await secureStorage.write(key: 'fcm_token', value: token);
      } else {
        print('❌ [FCM] 토큰 등록 실패: ${response.statusCode}');
        print('❌ [FCM] 응답: ${response.data}');
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 403) {
        print('⚠️ [FCM] 403 Forbidden - 학생 계정이 아님');
      } else {
        print('❌ [FCM] 토큰 등록 실패: $e');
      }
    } catch (e) {
      print('❌ [FCM] 토큰 등록 실패: $e');
    }
  }


  // 4. 알림 탭 처리 (백그라운드 → 포그라운드, 또는 앱 종료 상태)
  // RemoteMessage 또는 Map<String, dynamic> 둘 다 처리
  // static void _handleNotificationTap(dynamic messageOrData) {
  //   print('👆 [알림 탭] 호출됨');
  //
  //   Map<String, dynamic> data;
  //
  //   if (messageOrData is RemoteMessage) {
  //     // FCM에서 직접 호출된 경우
  //     print('👆 [알림 탭] RemoteMessage 데이터: ${messageOrData.data}');
  //     data = messageOrData.data;
  //   } else if (messageOrData is Map<String, dynamic>) {
  //     // LocalNotificationService 콜백에서 호출된 경우
  //     print('👆 [알림 탭] Map 데이터: $messageOrData');
  //     data = messageOrData;
  //   } else {
  //     print('❌ [알림 탭] 알 수 없는 데이터 타입');
  //     return;
  //   }
  //
  //   // 알림 읽음 처리
  //   final notificationId = data['notification_id'];
  //   if (notificationId != null) {
  //     _markNotificationAsRead(notificationId.toString());
  //   }
  //
  //   // 위젯 트리가 완전히 빌드될 때까지 대기
  //   WidgetsBinding.instance.addPostFrameCallback((_) {
  //     // 추가 딜레이로 안정성 확보
  //     Future.delayed(const Duration(milliseconds: 300), () {
  //       _navigateByNotificationType(data);
  //     });
  //   });
  // }

  // 알림 데이터에 따라 화면 이동
  // static void _navigateByNotificationType(Map<String, dynamic> data) {
  //   print('🧭 [네비게이션] 시작 - 데이터: $data');
  //
  //   // navigatorKey가 null이거나 currentState가 null인 경우
  //   if (navigatorKey == null) {
  //     print('❌ [네비게이션] navigatorKey가 null입니다');
  //     return;
  //   }
  //
  //   if (navigatorKey!.currentState == null) {
  //     print('❌ [네비게이션] currentState가 null입니다');
  //     return;
  //   }
  //
  //   final type = data['type'];
  //   print('🧭 [네비게이션] 타입: $type');
  //
  //   switch (type) {
  //     case 'post_comment':
  //     case 'comment_reply':
  //       final postId = data['post_id'];
  //       if (postId != null) {
  //         print('📍 [네비게이션] 게시글 상세로 이동: $postId');
  //
  //         // 🔍 현재 화면이 같은 게시글인지 확인
  //         final currentContext = navigatorKey!.currentContext;
  //         if (currentContext != null) {
  //           final currentRoute = ModalRoute.of(currentContext);
  //           if (currentRoute?.settings.name == '/post_detail') {
  //             final currentArgs = currentRoute?.settings.arguments;
  //             if (currentArgs is Map && currentArgs['postId'] == int.parse(postId.toString())) {
  //               print('✅ [네비게이션] 이미 같은 게시글 화면 - 새로고침 트리거');
  //               // 같은 화면이면 새로고침만 수행 (PostDetailPage에서 처리)
  //               return;
  //             }
  //           }
  //         }
  //
  //         try {
  //           navigatorKey!.currentState!.push(
  //             MaterialPageRoute(
  //               settings: RouteSettings(
  //                 name: '/post_detail',
  //                 arguments: {'postId': int.parse(postId.toString())},
  //               ),
  //               builder: (_) => PostDetailPage(postId: int.parse(postId.toString())),
  //             ),
  //           );
  //           print('✅ [네비게이션] 게시글 이동 성공');
  //         } catch (e) {
  //           print('❌ [네비게이션] 게시글 이동 실패: $e');
  //         }
  //       } else {
  //         print('⚠️ [네비게이션] post_id가 없습니다');
  //       }
  //       break;
  //
  //     case 'chat_message':
  //       final chatRoomId = data['chat_room_id'];
  //       final roomTitle = data['room_title'] ?? '채팅방';
  //       if (chatRoomId != null) {
  //         print('📍 [네비게이션] 채팅방으로 이동: $chatRoomId (제목: $roomTitle)');
  //
  //         // 🔍 현재 화면이 같은 채팅방인지 확인
  //         final currentContext = navigatorKey!.currentContext;
  //         if (currentContext != null) {
  //           final currentRoute = ModalRoute.of(currentContext);
  //           if (currentRoute?.settings.name == '/chat_room') {
  //             final currentArgs = currentRoute?.settings.arguments;
  //             if (currentArgs is Map && currentArgs['roomId'] == int.parse(chatRoomId.toString())) {
  //               print('✅ [네비게이션] 이미 같은 채팅방 화면 - 스킵 (웹소켓이 실시간 업데이트 처리)');
  //               // 이미 같은 채팅방에 있으면 아무것도 하지 않음
  //               // 웹소켓이 실시간으로 메시지를 업데이트하므로 새로고침 불필요
  //               return;
  //             }
  //           }
  //         }
  //
  //         try {
  //           navigatorKey!.currentState!.push(
  //             MaterialPageRoute(
  //               settings: RouteSettings(
  //                 name: '/chat_room',
  //                 arguments: {'roomId': int.parse(chatRoomId.toString())},
  //               ),
  //               builder: (_) => ChatRoomPage(
  //                 roomId: int.parse(chatRoomId.toString()),
  //                 roomTitle: roomTitle.toString(),
  //               ),
  //             ),
  //           );
  //           print('✅ [네비게이션] 채팅방 이동 성공');
  //         } catch (e) {
  //           print('❌ [네비게이션] 채팅방 이동 실패: $e');
  //         }
  //       } else {
  //         print('⚠️ [네비게이션] chat_room_id가 없습니다');
  //       }
  //       break;
  //
  //     default:
  //       print('⚠️ [네비게이션] 알 수 없는 타입: $type');
  //   }
  // }

  // FCM 서비스에 NavigatorKey 설정
  static void setNavigatorKey(GlobalKey<NavigatorState> key) {
    navigatorKey = key;
    print('✅ [FCM] NavigatorKey 설정 완료');
  }

  // 5. FCM 토큰 해제 (로그아웃 시)
  static Future<void> unregisterToken() async {
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      final token = await secureStorage.read(key: 'fcm_token');

      if (token == null) {
        print('⚠️ [FCM] 등록된 토큰 없음');
        return;
      }

      if (accessToken == null) {
        print('⚠️ [FCM] Access Token 없음 - 토큰 해제 스킵');
        return;
      }

      print('🔓 [FCM] 토큰 해제 시작...');

      final response = await _dio.delete(
        '$baseUrl/fcm/unregister',
        data: {'device_token': token},
        options: Options(
          headers: {
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json',
          },
        ),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        print('✅ [FCM] 토큰 해제 성공');
        await secureStorage.delete(key: 'fcm_token');
      } else {
        print('❌ [FCM] 토큰 해제 실패: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('❌ [FCM] 토큰 해제 실패: $e');
    } catch (e) {
      print('❌ [FCM] 토큰 해제 실패: $e');
    }
  }

  // 6. 알림 읽음 처리
  // static Future<void> _markNotificationAsRead(String notificationId) async {
  //   try {
  //     final accessToken = await secureStorage.read(key: accessTokenKey);
  //     if (accessToken == null) {
  //       print('⚠️ [FCM] 알림 읽음 - Access Token 없음');
  //       return;
  //     }
  //
  //     print('📤 [FCM] 알림 ID $notificationId 읽음 처리 시작');
  //
  //     final response = await _dio.put(
  //       '$baseUrl/notifications/$notificationId/read',
  //       options: Options(
  //         headers: {
  //           'Authorization': 'Bearer $accessToken',
  //           'Content-Type': 'application/json',
  //         },
  //       ),
  //     ).timeout(const Duration(seconds: 5));
  //
  //     if (response.statusCode == 200) {
  //       print('✅ [FCM] 알림 ID $notificationId 읽음 처리 완료');
  //     } else {
  //       print('❌ [FCM] 알림 읽음 처리 실패: ${response.statusCode}');
  //     }
  //   } on DioException catch (e) {
  //     print('❌ [FCM] 알림 읽음 처리 실패: $e');
  //   } catch (e) {
  //     print('❌ [FCM] 알림 읽음 처리 오류: $e');
  //   }
  // }
}
