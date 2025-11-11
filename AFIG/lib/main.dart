// 이 부분 수정 금지
import 'package:flutter/material.dart';
import 'home_tab.dart'; // 메인화면 분리
import 'board_tab.dart'; // 게시판 탭 추가
import 'chat_tab.dart'; // 채팅 탭 추가
import 'timetable_tab.dart'; // 시간표 탭 추가
import 'dart:convert'; // JSON 인코딩/디코딩을 위해 필요
import 'package:http/http.dart' as http; // HTTP 통신
import 'package:dio/dio.dart'; // Dio HTTP 클라이언트
import 'my_info_page.dart';
import 'search_page.dart';
import 'utils/storage.dart'; // 통합 스토리지
import 'splash_screen.dart'; // 스플래시 화면 추가
import 'services/background_token_service.dart'; // 백그라운드 서비스
import 'package:firebase_core/firebase_core.dart'; // Firebase 핵심
import 'package:firebase_messaging/firebase_messaging.dart'; // FCM
import 'services/fcm_service.dart'; // FCM 서비스
import 'utils/local_notification_service.dart'; // 로컬 알림 (백그라운드 핸들러용)
import 'screens/notification_history_screen.dart'; // 알림 히스토리 화면
import 'post_detail_page.dart'; // 게시글 상세 (알림 네비게이션용)
import 'chat_room_page.dart'; // 채팅방 (알림 네비게이션용)
import 'board_category_page.dart'; // 게시판 카테고리 (알림 네비게이션용)
import 'models/board_models.dart'; // BoardCategory enum


const String baseUrl = 'http://lcsvictory.cloud:5250';
const String loginEndpoint = '/login';
const String attendanceEndpoint = '/attendance';
// NavigatorKey (FCM 딥링킹용)
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// 백그라운드 메시지 핸들러 (Top-level 함수)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print('📩 [백그라운드] FCM 메시지 처리: ${message.notification?.title}');
  print('📩 [백그라운드] 데이터: ${message.data}');
  
  // 백그라운드에서도 알림 채널을 사용할 수 있도록 LocalNotificationService 초기화
  // 단, 콜백은 설정하지 않음 (백그라운드에서는 FCM이 자동으로 알림 표시)
  try {
    await LocalNotificationService.initialize();
    print('✅ [백그라운드] LocalNotificationService 초기화 완료');
  } catch (e) {
    print('❌ [백그라운드] LocalNotificationService 초기화 실패: $e');
  }
  
  await FCMService.handleBackgroundMessage(message);
}

// 이 부분 수정 금지
void main() async {
  print('🚀🚀🚀 [Main] 앱 시작!');
  WidgetsFlutterBinding.ensureInitialized();
  
  // Firebase 초기화
  print('🔧 [Main] Firebase 초기화 중...');
  await Firebase.initializeApp();
  print('✅ [Main] Firebase 초기화 완료');
  
  // LocalNotificationService 초기화 (알림 채널 생성 + 클릭 콜백 설정)
  // 백그라운드에서도 알림이 제대로 표시되도록 앱 시작 시 초기화
  print('🔧 [Main] LocalNotificationService 초기화 중...');
  await LocalNotificationService.initialize(
    onTap: (data) {
      print('🔔 [Main] 로컬 알림 클릭: $data');
      _handleBackgroundNotificationTap(data);
    },
  );
  print('✅ [Main] LocalNotificationService 초기화 완료');
  
  // FCM 백그라운드 핸들러 등록
  print('🔧 [Main] FCM 백그라운드 핸들러 등록 중...');
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  print('✅ [Main] FCM 백그라운드 핸들러 등록 완료');
  
  // 🔥 중요: 포그라운드 메시지 리스너 등록 (앱 시작 시점)
  print('🔧 [Main] 포그라운드 FCM 리스너 등록 중...');
  FirebaseMessaging.onMessage.listen(
    (RemoteMessage message) {
      print('📬📬📬 [Main] 포그라운드 FCM 메시지 수신!');
      print('📬 [Main] messageId: ${message.messageId}');
      print('📬 [Main] sentTime: ${message.sentTime}');
      print('📬 [Main] notification: ${message.notification?.toMap()}');
      print('📬 [Main] data: ${message.data}');
      print('📬 [Main] data type: ${message.data['type']}');  // 타입 확인
      
      // LocalNotificationService를 통해 알림 표시
      if (message.notification != null) {
        print('✅ [Main] notification 필드 있음 - 알림 표시');
        LocalNotificationService.showNotification(
          title: message.notification!.title ?? '알림',
          body: message.notification!.body ?? '',
          data: message.data,
          id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        );
      } else if (message.data.isNotEmpty) {
        print('✅ [Main] data-only 메시지 - 알림 표시');
        print('🔍 [Main] data.keys: ${message.data.keys}');
        print('🔍 [Main] data[\'title\']: ${message.data['title']}');
        print('🔍 [Main] data[\'body\']: ${message.data['body']}');
        LocalNotificationService.showNotification(
          title: message.data['title'] ?? '알림',
          body: message.data['body'] ?? '새로운 알림이 도착했습니다.',
          data: message.data,
          id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        );
      } else {
        print('⚠️ [Main] notification과 data 모두 없음');
      }
    },
    onError: (error) {
      print('❌❌❌ [Main] FCM onMessage 에러: $error');
    },
    onDone: () {
      print('⚠️⚠️⚠️ [Main] FCM onMessage 스트림 종료됨');
    },
    cancelOnError: false,
  );
  print('✅ [Main] 포그라운드 FCM 리스너 등록 완료');
  
  // 🔥 중요: 백그라운드 알림 클릭 리스너 등록
  // 앱 시작 시점에 등록해야 로그인 전에도 작동함
  FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
    print('🔔 [Main] 백그라운드 알림 클릭 감지!');
    print('🔔 [Main] 데이터: ${message.data}');
    
    // FCMService가 초기화되지 않았을 수 있으므로 직접 처리
    // 로그인 후 홈 화면에서 네비게이션 실행
    Future.delayed(const Duration(seconds: 1), () {
      if (navigatorKey.currentState != null) {
        _handleBackgroundNotificationTap(message.data);
      } else {
        // 아직 앱이 완전히 로드되지 않았다면 추가 대기
        print('⏳ [Main] 앱 로드 대기 중...');
        Future.delayed(const Duration(seconds: 2), () {
          _handleBackgroundNotificationTap(message.data);
        });
      }
    });
  });
  
  // 앱이 종료된 상태에서 알림 클릭으로 실행된 경우
  final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
  if (initialMessage != null) {
    print('🔔 [Main] 종료 상태에서 알림으로 앱 실행!');
    print('🔔 [Main] 데이터: ${initialMessage.data}');
    
    // 앱 완전 로드 후 처리
    Future.delayed(const Duration(seconds: 2), () {
      _handleBackgroundNotificationTap(initialMessage.data);
    });
  }
  
  runApp(const InhatcAttendanceApp());
}

// 백그라운드 알림 클릭 처리 헬퍼 함수
void _handleBackgroundNotificationTap(Map<String, dynamic> data) {
  print('🧭 [Main] 알림 네비게이션 시작 - 데이터: $data');
  
  if (navigatorKey.currentState == null) {
    print('❌ [Main] NavigatorState가 아직 준비되지 않음');
    return;
  }
  
  // 알림 ID가 있으면 읽음 처리
  final notificationId = data['notification_id'];
  if (notificationId != null) {
    _markNotificationAsRead(notificationId.toString());
  }
  
  final type = data['type'];
  print('🧭 [Main] 타입: $type');
  
  switch (type) {
    case 'post_comment':
    case 'comment_reply':
      final postId = data['post_id'];
      if (postId != null) {
        print('📍 [Main] 게시글 상세로 이동: $postId');
        _navigateToPostWithContext(int.parse(postId.toString()), data);
      }
      break;
      
    case 'chat_message':
      final chatRoomId = data['chat_room_id'];
      final roomTitle = data['room_title'] ?? '채팅방';
      if (chatRoomId != null) {
        print('📍 [Main] 채팅방으로 이동: $chatRoomId');
        _navigateToChatWithContext(int.parse(chatRoomId.toString()), roomTitle.toString());
      }
      break;
      
    default:
      print('⚠️ [Main] 알 수 없는 타입: $type');
  }
}

// 게시글로 올바른 경로로 이동 (게시판 탭 → 카테고리 → 게시글)
void _navigateToPostWithContext(int postId, Map<String, dynamic> data) {
  // 🔍 Navigator의 현재 라우트 확인 (백그라운드에서도 작동)
  bool isAlreadyInSamePost = false;
  
  navigatorKey.currentState?.popUntil((route) {
    // 최상위 라우트를 확인
    if (route.settings.name == '/post_detail') {
      final args = route.settings.arguments;
      if (args is Map && args['postId'] == postId) {
        print('✅ [Main] 이미 같은 게시글 화면 감지 - postId: $postId');
        isAlreadyInSamePost = true;
      }
    }
    return true; // popUntil을 중단하지 않고 모든 라우트 확인만 함
  });
  
  if (isAlreadyInSamePost) {
    print('✅ [Main] 같은 게시글에서 알림 수신 - 네비게이션 스킵 (포그라운드 복귀 시 자동 새로고침)');
    // 이미 같은 게시글에 있으면 아무것도 하지 않음
    // PostDetailPage의 didChangeAppLifecycleState에서 포그라운드 복귀 시
    // 자동으로 게시글 및 댓글 새로고침됨
    return;
  }
  
  // 카테고리 정보 추출 (서버에서 category_id를 보내야 함)
  final categoryId = data['category_id'];
  BoardCategory? category;
  
  if (categoryId != null) {
    switch (categoryId.toString()) {
      case '1':
      case 'free':
        category = BoardCategory.free;
        break;
      case '2':
      case 'market':
        category = BoardCategory.market;
        break;
      case '3':
      case 'info':
        category = BoardCategory.info;
        break;
      case '4':
      case 'hobby':
        category = BoardCategory.hobby;
        break;
      default:
        print('⚠️ [Main] 알 수 없는 카테고리 ID: $categoryId');
    }
  }
  
  // 🎯 한 번에 올바른 네비게이션 스택 구축
  // HomeScreen(게시판 탭) → BoardCategoryPage → PostDetailPage
  navigatorKey.currentState!.pushAndRemoveUntil(
    MaterialPageRoute(
      builder: (_) => const HomeScreen(initialTabIndex: 2),
    ),
    (route) => false,  // 모든 이전 라우트 제거
  );
  
  // 약간의 딜레이 후 스택에 추가 (HomeScreen이 빌드될 시간 확보)
  Future.delayed(const Duration(milliseconds: 50), () {
    if (category != null) {
      // 카테고리 페이지 추가 (렌더링되지만 즉시 게시글로 이동)
      navigatorKey.currentState!.push(
        MaterialPageRoute(
          builder: (_) => BoardCategoryPage(category: category!),
        ),
      );
      
      // 즉시 게시글 페이지 추가
      Future.delayed(const Duration(milliseconds: 50), () {
        navigatorKey.currentState!.push(
          MaterialPageRoute(
            settings: RouteSettings(
              name: '/post_detail',
              arguments: {'postId': postId},
            ),
            builder: (_) => PostDetailPage(postId: postId),
          ),
        );
      });
    } else {
      // category_id가 없으면 바로 게시글로 이동
      print('⚠️ [Main] category_id 없음 - 바로 게시글로 이동');
      navigatorKey.currentState!.push(
        MaterialPageRoute(
          settings: RouteSettings(
            name: '/post_detail',
            arguments: {'postId': postId},
          ),
          builder: (_) => PostDetailPage(postId: postId),
        ),
      );
    }
  });
}

// 카테고리를 거쳐서 게시글로 이동 - 더 이상 사용하지 않음
// (참고용으로 남겨둠)
void _navigateThroughCategoryOld(String categoryId, int postId) {
  // 카테고리 ID를 BoardCategory로 변환
  BoardCategory? category;
  switch (categoryId) {
    case '1':
    case 'free':
      category = BoardCategory.free;
      break;
    case '2':
    case 'market':
      category = BoardCategory.market;
      break;
    case '3':
    case 'info':
      category = BoardCategory.info;
      break;
    case '4':
    case 'hobby':
      category = BoardCategory.hobby;
      break;
    default:
      print('⚠️ [Main] 알 수 없는 카테고리 ID: $categoryId');
  }
  
  if (category != null) {
    // 카테고리 페이지로 이동
    navigatorKey.currentState!.push(
      MaterialPageRoute(
        builder: (_) => BoardCategoryPage(category: category!),
      ),
    ).then((_) {
      // 카테고리 페이지가 렌더링된 후 게시글로 이동
      Future.delayed(const Duration(milliseconds: 50), () {
        navigatorKey.currentState!.push(
          MaterialPageRoute(
            settings: RouteSettings(
              name: '/post_detail',
              arguments: {'postId': postId},
            ),
            builder: (_) => PostDetailPage(postId: postId),
          ),
        );
      });
    });
  } else {
    // 카테고리를 알 수 없으면 바로 게시글로 이동
    navigatorKey.currentState!.push(
      MaterialPageRoute(
        settings: RouteSettings(
          name: '/post_detail',
          arguments: {'postId': postId},
        ),
        builder: (_) => PostDetailPage(postId: postId),
      ),
    );
  }
}

// 채팅방으로 올바른 경로로 이동 (채팅 탭 → 채팅방)
void _navigateToChatWithContext(int chatRoomId, String roomTitle) {
  // 🔍 Navigator의 현재 라우트 확인 (백그라운드에서도 작동)
  bool isAlreadyInSameChatRoom = false;
  
  navigatorKey.currentState?.popUntil((route) {
    // 최상위 라우트를 확인
    if (route.settings.name == '/chat_room') {
      final args = route.settings.arguments;
      if (args is Map && args['roomId'] == chatRoomId) {
        print('✅ [Main] 이미 같은 채팅방 화면 감지 - roomId: $chatRoomId');
        isAlreadyInSameChatRoom = true;
      }
    }
    return true; // popUntil을 중단하지 않고 모든 라우트 확인만 함
  });
  
  if (isAlreadyInSameChatRoom) {
    print('✅ [Main] 같은 채팅방에서 알림 수신 - 네비게이션 스킵 (포그라운드 복귀만 처리)');
    // 이미 같은 채팅방에 있으면 아무것도 하지 않음
    // ChatRoomPage의 didChangeAppLifecycleState에서 포그라운드 복귀 시
    // 자동으로 소켓 재연결 및 읽음 처리됨
    return;
  }
  
  // 1단계: 홈 화면으로 돌아가되 채팅 탭(index=3)을 선택
  navigatorKey.currentState!.pushAndRemoveUntil(
    MaterialPageRoute(
      builder: (_) => const HomeScreen(initialTabIndex: 3),
    ),
    (route) => false,  // 모든 이전 라우트 제거
  );
  
  // 2단계: 약간의 딜레이 후 채팅방으로 이동
  Future.delayed(const Duration(milliseconds: 100), () {
    navigatorKey.currentState!.push(
      MaterialPageRoute(
        settings: RouteSettings(
          name: '/chat_room',
          arguments: {'roomId': chatRoomId},
        ),
        builder: (_) => ChatRoomPage(
          roomId: chatRoomId,
          roomTitle: roomTitle,
        ),
      ),
    ).then((shouldRefresh) {
      // 채팅방에서 나올 때 채팅 목록 새로고침
      if (shouldRefresh == true) {
        print('🔄 [Main] 채팅방에서 나옴 - 채팅 목록 새로고침 트리거');
        // ChatTab에게 새로고침 신호 보내기
        // (ChatTab에서 처리할 수 있도록 이벤트 발생)
      }
    });
  });
}

// 알림 읽음 처리 함수
Future<void> _markNotificationAsRead(String notificationId) async {
  try {
    final accessToken = await secureStorage.read(key: accessTokenKey);
    if (accessToken == null) {
      print('⚠️ [알림 읽음] Access Token 없음');
      return;
    }
    
    print('📤 [알림 읽음] 알림 ID $notificationId 읽음 처리 시작');
    
    final response = await http.put(
      Uri.parse('$baseUrl/notifications/$notificationId/read'),
      headers: {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      },
    ).timeout(const Duration(seconds: 5));
    
    if (response.statusCode == 200) {
      print('✅ [알림 읽음] 알림 ID $notificationId 읽음 처리 완료');
    } else {
      print('❌ [알림 읽음] 실패: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ [알림 읽음] 오류: $e');
  }
}

class InhatcAttendanceApp extends StatelessWidget {
  const InhatcAttendanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    // FCM NavigatorKey 설정 (앱 빌드 시점에 설정)
    FCMService.setNavigatorKey(navigatorKey);
    
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'ALL for 인공',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1565C0)),
        useMaterial3: true,
        textTheme: const TextTheme(
          headlineLarge: TextStyle(fontWeight: FontWeight.w700),
          titleLarge: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      debugShowCheckedModeBanner: false,
      initialRoute: '/',
      routes: {
        '/': (_) => const SplashScreen(), // 스플래시 화면을 초기 화면으로
        '/login': (_) => const LoginScreen(),
        '/home': (_) => const HomeScreen(),
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _idController = TextEditingController();
  final _pwdController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscure = true;
  bool _isLoading = false; // 로딩 상태를 관리할 변수

  @override
  void dispose() {
    _idController.dispose();
    _pwdController.dispose();
    super.dispose();
  }

  // 백엔드 서버와 통신하는 로그인 함수
  Future<void> _onLogin() async {
    // 폼 유효성 검사
    if (_idController.text.trim().isEmpty) {
      _showErrorDialog('아이디를 입력하세요.');
      return;
    }

    if (_pwdController.text.isEmpty) {
      _showErrorDialog('비밀번호를 입력하세요.');
      return;
    }

    // 로딩 상태 시작
    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    // 이 부분 수정 금지
    const String serverUrl = baseUrl + loginEndpoint;
    // 이 부분 수정 금지
    try {
      // 서버에 POST 요청 보내기
      final response = await http.post(
        Uri.parse(serverUrl),
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode({
          'username': _idController.text, // 서버에서 받는 key가 'studentId'인 경우
          'password': _pwdController.text,
        }),
      ).timeout(const Duration(seconds: 10)); // 10초 타임아웃 설정
      // 응답 상태 코드 확인
      if (response.statusCode == 200) {
        final responseBody = jsonDecode(utf8.decode(response.bodyBytes));
        final String? accessToken = responseBody['access_token'];
        final String? refreshToken = responseBody['refresh_token'];

        if (accessToken != null && refreshToken != null) {
          print('💾 [LOGIN-DEBUG] Storage 인스턴스: ${secureStorage.hashCode}');
          print('💾 [LOGIN-DEBUG] 저장 시작 - 사용자: ${_idController.text}');
          print('💾 [LOGIN-DEBUG] 저장할 토큰 전체: $accessToken');
          
          await secureStorage.write(key: accessTokenKey, value: accessToken);
          await secureStorage.write(key: refreshTokenKey, value: refreshToken);
          await secureStorage.write(key: studentNumberKey, value: _idController.text); // 학번도 저장
          
          // 🔐 자동 로그인용 ID/PW 저장
          await secureStorage.write(key: savedUsernameKey, value: _idController.text);
          await secureStorage.write(key: savedPasswordKey, value: _pwdController.text);
          print('🔐 자동 로그인 정보 저장 완료');
          
          // 저장 후 바로 읽어서 확인
          final savedToken = await secureStorage.read(key: accessTokenKey);
          print('💾 [LOGIN-DEBUG] 저장 후 읽기 확인: ${savedToken == accessToken ? "✅ 일치" : "❌ 불일치"}');
          if (savedToken != accessToken) {
            print('⚠️ [LOGIN-DEBUG] 저장된 토큰: $savedToken');
            print('⚠️ [LOGIN-DEBUG] 원본 토큰: $accessToken');
          }
          
          print('✅ 로그인 성공 - 사용자: ${_idController.text}, 토큰: ${accessToken.substring(0, 30)}...');
          
          // 백그라운드 토큰 갱신 서비스 시작
          // await BackgroundTokenService.initialize();
          
          // ✅ FCM 초기화 및 토큰 등록
          await FCMService.initialize();
          
          if (mounted){
            Navigator.of(context).pushReplacementNamed('/home');
          }
        } else {
          _showErrorDialog('로그인에 실패했습니다: 서버로부터 유효한 응답을 받지 못했습니다.');
        }
      } else {
        // 로그인 실패 (예: 401 Unauthorized)
        final errorBody = jsonDecode(utf8.decode(response.bodyBytes));
        final errorMessage = errorBody['message'] ?? '아이디 또는 비밀번호가 올바르지 않습니다.';
        _showErrorDialog(errorMessage);
      }
    } catch (e) {
      // 네트워크 오류, 타임아웃 등 예외 발생 시
      _showErrorDialog('로그인 중 오류가 발생했습니다. 네트워크 연결을 확인해주세요.\n\n오류: ${e.runtimeType}');
    } finally {
      // 요청 완료 후 로딩 상태 해제
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // 사용자에게 에러를 보여주는 다이얼로그 함수
  void _showErrorDialog(String message) {
    if (mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('로그인 실패'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('확인'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final height = media.size.height;
    final basePadding = width > 480 ? 48.0 : 24.0;

    const designHeight = 860.0;
    const designWidth  = 412.0;

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final safeTop = media.padding.top;
          final viewInsets = media.viewInsets.bottom;
          final usableHeight = constraints.maxHeight - safeTop - viewInsets;

          final scaleH = (usableHeight / designHeight).clamp(0.78, 1.20);
          final rawTopSpacing = (155.0 * scaleH).clamp(70.0, 190.0);
          final rawGapSpacing = (68.0 * scaleH).clamp(40.0, 120.0);

          var topSpacing = (rawTopSpacing - 14).clamp(50.0, 170.0);
          var gapSpacing = rawGapSpacing;

          final shift = topSpacing * 0.30;
          topSpacing -= shift;
          gapSpacing += shift;

          final horizontalShift = (width * 0.02).clamp(6.0, 18.0);

          final logoSection = ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: EdgeInsets.only(left: horizontalShift),
              child: _LogoAndTitleSection(
                scale: ((width / designWidth).clamp(0.85, 1.15) *
                    (height / designHeight).clamp(0.85, 1.10))
                    .clamp(0.85, 1.15),
              ),
            ),
          );

          final formCard = ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: (basePadding * 0.8).clamp(16.0, 32.0),
                vertical: basePadding,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _idController,
                      decoration: const InputDecoration(
                        labelText: '아이디',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => (v == null || v.isEmpty) ? '아이디를 입력하세요' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _pwdController,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        labelText: '비밀번호',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      validator: (v) => (v == null || v.isEmpty) ? '비밀번호를 입력하세요' : null,
                    ),
                    const SizedBox(height: 10),
                    // Align(
                    //   alignment: Alignment.centerRight,
                    //   child: TextButton(
                    //     onPressed: () {},
                    //     child: const Text('비밀번호 재설정'),
                    //   ),
                    // ),
                    const SizedBox(height: 8),

                    // --- [수정된 부분] 로그인 버튼 ---
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: _isLoading ? null : _onLogin, // 로딩 중일 때 비활성화
                        child: _isLoading
                            ? const SizedBox( // 로딩 중일 때 인디케이터 표시
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: Colors.white,
                          ),
                        )
                            : const Text('로그인'), // 평상시
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          // ... 기존 build 메서드의 하단 부분 (변경 없음)
          // 넓은 화면(태블릿/가로) – 좌우 배치
          if (constraints.maxWidth >= 820) {
            final sideGap = (constraints.maxWidth * 0.06).clamp(60.0, 160.0);
            return Padding(
              padding: EdgeInsets.only(
                top: (usableHeight * 0.10).clamp(40.0, 140.0) + safeTop - 10,
                bottom: viewInsets,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: EdgeInsets.only(right: sideGap / 2, left: horizontalShift),
                        child: logoSection,
                      ),
                    ),
                  ),
                  SizedBox(width: sideGap),
                  Flexible(
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: formCard,
                    ),
                  ),
                ],
              ),
            );
          }

          // 일반(모바일 세로) – 세로 스크롤 방식
          return SingleChildScrollView(
            padding: EdgeInsets.only(
              top: safeTop,
              bottom: 24 + viewInsets,
            ),
            child: Column(
              children: [
                SizedBox(height: topSpacing),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: basePadding),
                  child: logoSection,
                ),
                SizedBox(height: gapSpacing),
                Center(child: formCard),
              ],
            ),
          );
        },
      ),
    );
  }
}


// 메인화면(HomeScreen)에서 HomeTab만 외부 파일에서 사용
class HomeScreen extends StatefulWidget {
  final int? initialTabIndex;  // 초기 탭 인덱스 (알림에서 왔을 때)
  
  const HomeScreen({
    super.key,
    this.initialTabIndex,
  });
  
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  int _unreadNotificationCount = 0;

  @override
  void initState() {
    super.initState();
    // 초기 탭 설정 (알림에서 왔을 때)
    if (widget.initialTabIndex != null) {
      _currentIndex = widget.initialTabIndex!;
    }
    // 앱 생명주기 관찰자 등록
    WidgetsBinding.instance.addObserver(this);
    // 읽지 않은 알림 개수 가져오기
    _fetchUnreadNotificationCount();
    // 최초 진입 시 토큰 확인
    _checkAndRefreshToken();
  }

  @override
  void dispose() {
    // 앱 생명주기 관찰자 제거
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // 앱이 포그라운드로 돌아올 때 호출
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    
    if (state == AppLifecycleState.resumed) {
      print('📱 앱이 포그라운드로 돌아옴 - 토큰 확인 시작');
      _checkAndRefreshToken();
      _fetchUnreadNotificationCount(); // 알림 개수 갱신
    }
  }

  // 읽지 않은 알림 개수 가져오기
  Future<void> _fetchUnreadNotificationCount() async {
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      final dio = Dio();
      final response = await dio.get(
        'http://lcsvictory.cloud:5250/notifications/history',
        queryParameters: {'unread_only': 'true'},  // 문자열 'true'로 전송
        options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
      );

      if (response.statusCode == 200) {
        // API 응답 구조: { notifications: [], pagination: {} }
        final notifications = response.data['notifications'] as List?;
        if (mounted) {
          setState(() {
            _unreadNotificationCount = notifications?.length ?? 0;
          });
        }
      }
    } catch (e) {
      print('❌ 읽지 않은 알림 개수 조회 실패: $e');
    }
  }

  // 토큰 확인 및 필요시 갱신
  Future<void> _checkAndRefreshToken() async {
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) {
        print('⚠️ Access Token 없음');
        return;
      }

      // 토큰 만료 시간 확인
      final parts = accessToken.split('.');
      if (parts.length == 3) {
        final payload = parts[1];
        String normalized = payload.replaceAll('-', '+').replaceAll('_', '/');
        while (normalized.length % 4 != 0) {
          normalized += '=';
        }

        final decoded = jsonDecode(utf8.decode(base64Decode(normalized)));
        final exp = decoded['exp'] as int;
        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final remainingTime = exp - now;
        final remainingHours = remainingTime / 3600;

        print('🔍 [포그라운드] 토큰 남은 시간: ${remainingHours.toStringAsFixed(1)}시간');

        // 22시간 이하 남았으면 갱신
        if (remainingTime <= 79200) { // 22시간 = 79,200초
          print('🔄 [포그라운드] 토큰 갱신 시작 (22시간 미만 남음)');
          
          final refreshToken = await secureStorage.read(key: refreshTokenKey);
          if (refreshToken != null) {
            final success = await _refreshAccessToken(refreshToken);
            if (success) {
              print('✅ [포그라운드] 토큰 갱신 성공');
            } else {
              print('❌ [포그라운드] 토큰 갱신 실패');
            }
          }
        } else {
          print('✅ [포그라운드] 토큰 충분히 유효 (갱신 불필요)');
        }
      }
    } catch (e) {
      print('❌ [포그라운드] 토큰 확인 에러: $e');
    }
  }

  // Refresh Token으로 Access Token 갱신
  Future<bool> _refreshAccessToken(String refreshToken) async {
    try {
      const serverUrl = 'http://lcsvictory.cloud:5250/refresh';
      final response = await http.post(
        Uri.parse(serverUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh_token': refreshToken}),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final newAccessToken = data['access_token'];
        final newRefreshToken = data['refresh_token'];

        if (newAccessToken != null) {
          await secureStorage.write(key: accessTokenKey, value: newAccessToken);
          if (newRefreshToken != null) {
            await secureStorage.write(key: refreshTokenKey, value: newRefreshToken);
          }
          return true;
        }
      }
    } catch (e) {
      print('❌ 토큰 갱신 에러: $e');
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomeTab(), // 외부 파일에서 import
      const TimetableTab(), // 시간표 탭
      const BoardTab(), // 게시판 탭
      const ChatTab(), // 채팅 탭
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 64,
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(left: 20), // ← 오른쪽으로 이동
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipOval(
                child: Image.asset(
                  'assets/inha_logo.png',
                  width: 36,
                  height: 36,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    width: 36,
                    height: 36,
                    color: Colors.grey.shade200,
                    child: const Icon(Icons.school, size: 22, color: Colors.grey),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.black,
                    letterSpacing: 0,
                  ),
                  children: [
                    TextSpan(text: 'ALL for '),
                    TextSpan(
                      text: '인공',
                      style: TextStyle(color: Color(0xFF1565C0)),
                    ),
                  ],
                ),
              ),
              const Spacer(),

              // 시간표 탭(인덱스 1)일 때만 연필 아이콘 표시
              if (_currentIndex == 1)
                IconButton(
                  icon: const Icon(Icons.edit_outlined, color: Colors.black87, size: 26),
                  onPressed: () {
                    // TODO: 학기 변경 기능
                  },
                  splashRadius: 22,
                ),
              // 게시판 탭(인덱스 2)일 때만 검색 아이콘 표시
              if (_currentIndex == 2)
                IconButton(
                  icon: const Icon(Icons.search, color: Colors.black87, size: 26),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SearchPage()),
                    );
                  },
                  splashRadius: 22,
                ),
              // 알림 아이콘 (홈탭에서만 표시)
              if (_currentIndex == 0)
                IconButton(
                  icon: Badge(
                    isLabelVisible: _unreadNotificationCount > 0,
                    backgroundColor: Colors.red,
                    label: _unreadNotificationCount > 99 
                      ? const Text('99+', style: TextStyle(fontSize: 9))
                      : Text('$_unreadNotificationCount', style: const TextStyle(fontSize: 10)),
                    child: const Icon(Icons.notifications_outlined, color: Colors.black87, size: 26),
                  ),
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const NotificationHistoryScreen()),
                    );
                    // 알림 화면에서 돌아올 때 개수 갱신
                    _fetchUnreadNotificationCount();
                  },
                  splashRadius: 22,
                ),
              // 마이페이지 아이콘
              IconButton(
                icon: const Icon(Icons.person, color: Colors.black87, size: 26),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MyInfoPage()),
                  );
                },
                splashRadius: 22,
              ),
              const SizedBox(width: 6),
            ],
          ),
        ),
        centerTitle: false,
      ),
      body: pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _currentIndex,
        selectedItemColor: const Color(0xFF1565C0), // 선택된 탭: 파란색
        unselectedItemColor: Colors.grey, // 선택되지 않은 탭: 회색
        backgroundColor: const Color(0xFFF3F4F6),
        showSelectedLabels: true,
        showUnselectedLabels: true,
        selectedFontSize: 13,
        unselectedFontSize: 12,
        items: [
          BottomNavigationBarItem(
            icon: Icon(_currentIndex == 0 ? Icons.home : Icons.home_outlined),
            label: '홈',
          ),
          BottomNavigationBarItem(
            icon: Icon(_currentIndex == 1 ? Icons.grid_on : Icons.grid_on_outlined),
            label: '시간표',
          ),
          BottomNavigationBarItem(
            icon: Icon(_currentIndex == 2 ? Icons.edit_note : Icons.edit_note_outlined),
            label: '게시판',
          ),
          BottomNavigationBarItem(
            icon: Icon(_currentIndex == 3 ? Icons.chat_bubble : Icons.chat_bubble_outline),
            label: '채팅',
          ),
        ],
        onTap: (idx) {
          setState(() {
            _currentIndex = idx;
          });
          // 홈탭으로 이동할 때마다 알림 개수 갱신
          if (idx == 0) {
            _fetchUnreadNotificationCount();
          }
        },
      ),
    );
  }
}

class _AllForInGongText extends StatelessWidget {
  const _AllForInGongText();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, bottom: 0), // bottom: 0 → 2, 회색선에 더 밀착
      child: Text.rich(
        TextSpan(
          text: 'ALL for ',
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: Colors.black,
          ),
          children: [
            TextSpan(
              text: '인공',
              style: TextStyle(
                color: Color(0xFF1565C0),
              ),
            ),
          ],
        ),
        textAlign: TextAlign.left,
      ),
    );
  }
}

// (Removed unused _GrayDivider widget – it was never referenced)
class _InhaCollegeText extends StatelessWidget {
  const _InhaCollegeText();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2), // top: 6 → 2, 회색선에 더 밀착
      child: Text(
        'Inha Technical College',
        textAlign: TextAlign.left,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 17,
        ),
      ),
    );
  }
}

class _LogoAndTitleSection extends StatelessWidget {
  const _LogoAndTitleSection({this.scale = 1.0});
  final double scale;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final logoSize = (80.0 * scale).clamp(80.0, 90.0);
    final gap = (width * 0).clamp(10.0, 22.0);
    final dividerWidthFactor =
        width < 360 ? 0.83 : width < 420 ? 0.85 : width < 480 ? 0.87 : 0.89;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
       Padding( // 로고만 살짝 오른쪽 이동
         padding: const EdgeInsets.only(left: 8),
         child: ClipOval(
           child: Image.asset(
             'assets/inha_logo.png',
             width: logoSize,
             height: logoSize,
             fit: BoxFit.cover,
             errorBuilder: (_, __, ___) => FlutterLogo(size: logoSize * 0.6),
           ),
         ),
       ),
        SizedBox(width: gap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _AllForInGongText(),
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: dividerWidthFactor,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    height: 1,
                    color: const Color(0xFFBDBDBD),
                  ),
                ),
              ),
              const _InhaCollegeText(),
            ],
          ),
        ),
      ],
    );
  }
}