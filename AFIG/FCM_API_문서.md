# FCM 푸시 알림 API 문서 (학생 전용)

> **대상**: Flutter 클라이언트 개발자  
> **버전**: 1.0  
> **최종 수정일**: 2025년 11월 9일

---

## 📌 목차

1. [개요](#개요)
2. [인증 방식](#인증-방식)
3. [API 엔드포인트](#api-엔드포인트)
4. [Flutter 통합 가이드](#flutter-통합-가이드)
5. [푸시 알림 타입](#푸시-알림-타입)
6. [오류 코드](#오류-코드)
7. [예제 코드](#예제-코드)

---

## 개요

### 기능 요약
- **FCM 토큰 등록/해제**: 디바이스에서 푸시 알림을 받기 위한 토큰 관리
- **알림 설정**: 사용자별 알림 on/off 설정
- **알림 히스토리**: 받은 알림 목록 조회 및 읽음 처리

### 지원 플랫폼
- ✅ Android
- ✅ iOS
- ✅ Web (PWA)

### 권한
- **학생만 사용 가능** (JWT `role=0`)
- 교수/직원은 FCM 기능 사용 불가

---

## 인증 방식

### JWT Bearer Token
모든 FCM API는 JWT 인증이 필요합니다.

```http
Authorization: Bearer <access_token>
```

### JWT Payload 구조
```json
{
  "username": "20211234",  // 학번
  "role": 0,               // 0=학생 (필수)
  "exp": 1699564800        // 만료 시간
}

```

### 권한 체크
- `role=0` (학생)이 아닌 경우 **403 Forbidden** 반환
- JWT가 없거나 만료된 경우 **401 Unauthorized** 반환

---

## API 엔드포인트

### 1. FCM 토큰 등록

**로그인 후 즉시 호출하여 디바이스를 등록합니다.**

#### `POST /fcm/register`

**Headers**
```http
Content-Type: application/json
Authorization: Bearer <access_token>
```

**Request Body**
```json
{
  "device_token": "fE7XkR9qT5e:APA91bH...",  // FCM 토큰 (필수)
  "device_type": "android"                   // android, ios, web (선택, 기본값: android)
}
```

**Response (200 OK)**
```json
{
  "message": "FCM token registered successfully",
  "student_number": "20211234",
  "device_type": "android"
}
```

**Response (400 Bad Request)**
```json
{
  "message": "device_token is required"
}
```

**Response (403 Forbidden)**
```json
{
  "message": "Access forbidden: Students only"
}
```

**특징**
- **한 학생당 하나의 FCM 토큰만 유지** (가장 최근 로그인 기기)
- 새 기기에서 로그인 시 **이전 기기의 토큰 자동 삭제**
- 이전 기기에서는 더 이상 푸시 알림을 받을 수 없음

---

### 2. FCM 토큰 해제

**로그아웃 시 호출하여 푸시 알림을 중지합니다.**

#### `DELETE /fcm/unregister`

**Headers**
```http
Content-Type: application/json
Authorization: Bearer <access_token>
```

**Request Body**
```json
{
  "device_token": "fE7XkR9qT5e:APA91bH..."  // 삭제할 FCM 토큰 (필수)
}
```

**Response (200 OK)**
```json
{
  "message": "FCM token unregistered successfully"
}
```

**Response (400 Bad Request)**
```json
{
  "message": "device_token is required"
}
```

**참고**
- `/logout` 엔드포인트에서도 `device_token`을 전달하면 자동 삭제됨
- 삭제된 토큰으로는 더 이상 푸시 알림이 발송되지 않음

---

### 3. 내 FCM 토큰 목록 조회

**현재 등록된 모든 디바이스를 확인합니다.**

#### `GET /fcm/tokens`

**Headers**
```http
Authorization: Bearer <access_token>
```

**Response (200 OK)**
```json
{
  "tokens": [
    {
      "id": 1,
      "device_type": "android",
      "token_preview": "fE7XkR9qT5e:APA91bH...",  // 처음 20자만 표시
      "created_at": "2025-11-01T10:30:00",
      "updated_at": "2025-11-09T14:20:00",
      "last_used_at": "2025-11-09T14:20:00"       // 마지막 알림 발송 시간
    }
  ],
  "total": 1
}
```

**참고**
- 한 학생당 하나의 토큰만 유지되므로 **항상 1개만 반환**
- 보안상 전체 토큰은 표시하지 않고 앞 20자만 반환
- `last_used_at`: 60일 이상 미사용 시 자동 삭제 (매일 새벽 3시)

---

### 4. 알림 설정 조회

**현재 알림 on/off 상태를 확인합니다.**

#### `GET /notifications/settings`

**Headers**
```http
Authorization: Bearer <access_token>
```

**Response (200 OK)**
```json
{
  "enable_all": true,              // 전체 알림 on/off
  "enable_post_comment": true,     // 게시글 댓글 알림
  "enable_comment_reply": true,    // 댓글 대댓글 알림
  "enable_chat_message": true      // 채팅 메시지 알림
}
```

**참고**
- 설정이 없는 경우 기본값은 모두 `true`
- `enable_all=false`면 모든 알림이 차단됨

---

### 5. 알림 설정 변경

**알림 on/off를 개별적으로 제어합니다.**

#### `PUT /notifications/settings`

**Headers**
```http
Content-Type: application/json
Authorization: Bearer <access_token>
```

**Request Body (부분 업데이트 가능)**
```json
{
  "enable_all": true,              // 선택 사항
  "enable_post_comment": false,    // 선택 사항
  "enable_comment_reply": true,    // 선택 사항
  "enable_chat_message": true      // 선택 사항
}
```

**예시 1: 전체 알림 끄기**
```json
{
  "enable_all": false
}
```

**예시 2: 댓글 알림만 끄기**
```json
{
  "enable_post_comment": false,
  "enable_comment_reply": false
}
```

**Response (200 OK)**
```json
{
  "message": "Notification settings updated successfully"
}
```

**Response (400 Bad Request)**
```json
{
  "message": "No fields to update"
}
```

---

### 6. 알림 히스토리 조회

**받은 알림 목록을 페이지네이션으로 조회합니다.**

#### `GET /notifications/history`

**Headers**
```http
Authorization: Bearer <access_token>
```

**Query Parameters**
| 파라미터 | 타입 | 필수 | 기본값 | 설명 |
|---------|------|------|-------|------|
| `page` | int | X | 1 | 페이지 번호 (1부터 시작) |
| `limit` | int | X | 20 | 페이지당 항목 수 (최대 100) |
| `unread_only` | boolean | X | false | 읽지 않은 알림만 조회 |

**Request Example**
```http
GET /notifications/history?page=1&limit=20&unread_only=true
```

**Response (200 OK)**
```json
{
  "notifications": [
    {
      "id": 123,
      "notification_type": "post_comment",
      "title": "새 댓글",
      "body": "홍길동님이 '과제 질문입니다' 게시글에 댓글을 남겼습니다.",
      "data": {
        "type": "post_comment",
        "post_id": "456",
        "comment_id": "789"
      },
      "sent_at": "2025-11-09T14:30:00",
      "is_read": false,
      "read_at": null
    },
    {
      "id": 122,
      "notification_type": "chat_message",
      "title": "김철수",
      "body": "안녕하세요! 프로젝트 관련 질문이 있습니다.",
      "data": {
        "type": "chat_message",
        "chat_room_id": "101",
        "sender_id": "20211111"
      },
      "sent_at": "2025-11-09T13:15:00",
      "is_read": true,
      "read_at": "2025-11-09T13:20:00"
    }
  ],
  "pagination": {
    "current_page": 1,
    "per_page": 20,
    "total": 45,
    "total_pages": 3
  }
}
```

---

### 7. 특정 알림 읽음 처리

**알림을 읽었음을 표시합니다.**

#### `PUT /notifications/{notification_id}/read`

**Headers**
```http
Authorization: Bearer <access_token>
```

**Path Parameters**
- `notification_id`: 알림 ID (정수)

**Request Example**
```http
PUT /notifications/123/read
```

**Response (200 OK)**
```json
{
  "message": "Notification marked as read"
}
```

**Response (404 Not Found)**
```json
{
  "message": "Notification not found"
}
```

**참고**
- 읽음 처리 시 `read_at` 타임스탬프 자동 기록
- 다른 학생의 알림은 접근 불가 (404 반환)

---

### 8. 모든 알림 읽음 처리

**읽지 않은 알림을 한 번에 모두 읽음 처리합니다.**

#### `PUT /notifications/read-all`

**Headers**
```http
Authorization: Bearer <access_token>
```

**Response (200 OK)**
```json
{
  "message": "All notifications marked as read",
  "updated_count": 12  // 읽음 처리된 알림 개수
}
```

---

## Flutter 통합 가이드

### 1. Firebase Messaging 설정

#### `pubspec.yaml`
```yaml
dependencies:
  firebase_core: ^2.24.0
  firebase_messaging: ^14.7.0
  flutter_local_notifications: ^16.2.0  # 포그라운드 알림용
```

#### `android/app/build.gradle`
```gradle
dependencies {
    implementation platform('com.google.firebase:firebase-bom:32.7.0')
    implementation 'com.google.firebase:firebase-messaging'
}
```

#### `ios/Runner/AppDelegate.swift`
```swift
import UIKit
import Flutter
import FirebaseCore
import FirebaseMessaging

@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    FirebaseApp.configure()
    
    // APNs 등록
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self
      let authOptions: UNAuthorizationOptions = [.alert, .badge, .sound]
      UNUserNotificationCenter.current().requestAuthorization(
        options: authOptions,
        completionHandler: {_, _ in })
    }
    
    application.registerForRemoteNotifications()
    
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
```

---

### 2. FCM 토큰 발급 및 등록

#### `main.dart`
```dart
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:dio/dio.dart';

// 백그라운드 메시지 핸들러 (Top-level 함수)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print('📩 백그라운드 메시지: ${message.notification?.title}');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  
  // 백그라운드 핸들러 등록
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: HomePage(),
    );
  }
}
```

#### `services/fcm_service.dart`
```dart
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:dio/dio.dart';

class FCMService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final Dio _dio = Dio();
  
  // 1. FCM 초기화 및 권한 요청
  static Future<void> initialize() async {
    // iOS 권한 요청
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    
    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print('✅ 알림 권한 허용됨');
      
      // FCM 토큰 발급
      String? token = await _messaging.getToken();
      if (token != null) {
        print('📱 FCM 토큰: $token');
        await registerToken(token);
      }
      
      // 토큰 갱신 감지
      _messaging.onTokenRefresh.listen((newToken) {
        print('🔄 FCM 토큰 갱신: $newToken');
        registerToken(newToken);
      });
      
      // 포그라운드 메시지 수신
      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
      
      // 백그라운드에서 알림 탭
      FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);
      
    } else {
      print('❌ 알림 권한 거부됨');
    }
  }
  
  // 2. FCM 토큰 서버 등록
  static Future<void> registerToken(String token) async {
    try {
      final response = await _dio.post(
        'https://your-server.com/fcm/register',
        data: {
          'device_token': token,
          'device_type': 'android',  // Platform.isIOS ? 'ios' : 'android'
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer ${await getAccessToken()}',
          },
        ),
      );
      
      if (response.statusCode == 200) {
        print('✅ FCM 토큰 등록 성공');
      }
    } catch (e) {
      print('❌ FCM 토큰 등록 실패: $e');
    }
  }
  
  // 3. 포그라운드 메시지 처리
  static void _handleForegroundMessage(RemoteMessage message) {
    print('📬 포그라운드 메시지 수신');
    print('제목: ${message.notification?.title}');
    print('내용: ${message.notification?.body}');
    print('데이터: ${message.data}');
    
    // 로컬 알림 표시 (flutter_local_notifications 사용)
    _showLocalNotification(message);
  }
  
  // 4. 알림 탭 처리 (백그라운드 → 포그라운드)
  static void _handleNotificationTap(RemoteMessage message) {
    print('👆 알림 탭됨: ${message.data}');
    
    final type = message.data['type'];
    
    switch (type) {
      case 'post_comment':
      case 'comment_reply':
        final postId = message.data['post_id'];
        // 게시글 상세 화면으로 이동
        navigatorKey.currentState?.pushNamed(
          '/post-detail',
          arguments: {'postId': postId},
        );
        break;
        
      case 'chat_message':
        final chatRoomId = message.data['chat_room_id'];
        // 채팅방으로 이동
        navigatorKey.currentState?.pushNamed(
          '/chat-room',
          arguments: {'roomId': chatRoomId},
        );
        break;
    }
  }
  
  // 5. FCM 토큰 해제 (로그아웃 시)
  static Future<void> unregisterToken() async {
    try {
      String? token = await _messaging.getToken();
      if (token != null) {
        await _dio.delete(
          'https://your-server.com/fcm/unregister',
          data: {'device_token': token},
          options: Options(
            headers: {
              'Authorization': 'Bearer ${await getAccessToken()}',
            },
          ),
        );
        print('✅ FCM 토큰 해제 성공');
      }
    } catch (e) {
      print('❌ FCM 토큰 해제 실패: $e');
    }
  }
  
  // 헬퍼 함수들
  static Future<String> getAccessToken() async {
    // SharedPreferences 등에서 JWT 토큰 가져오기
    return 'your_jwt_token';
  }
  
  static void _showLocalNotification(RemoteMessage message) {
    // flutter_local_notifications로 로컬 알림 표시
    // 구현 생략...
  }
}
```

---

### 3. 로그인/로그아웃 플로우

#### 로그인 후
```dart
Future<void> onLoginSuccess() async {
  // 1. JWT 토큰 저장
  await saveAccessToken(jwtToken);
  
  // 2. FCM 초기화 및 토큰 등록
  await FCMService.initialize();
  
  // 3. 홈 화면으로 이동
  Navigator.pushReplacementNamed(context, '/home');
}
```

#### 로그아웃 시
```dart
Future<void> onLogout() async {
  // 1. FCM 토큰 해제
  await FCMService.unregisterToken();
  
  // 2. 로그아웃 API 호출
  final token = await FCMService._messaging.getToken();
  await dio.post('/logout', data: {
    'device_token': token,  // 선택 사항
  });
  
  // 3. 로컬 데이터 삭제
  await clearAccessToken();
  
  // 4. 로그인 화면으로 이동
  Navigator.pushReplacementNamed(context, '/login');
}
```

---

### 4. 알림 설정 화면

#### `screens/notification_settings_screen.dart`
```dart
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

class NotificationSettingsScreen extends StatefulWidget {
  @override
  _NotificationSettingsScreenState createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  final Dio _dio = Dio();
  
  bool _enableAll = true;
  bool _enablePostComment = true;
  bool _enableCommentReply = true;
  bool _enableChatMessage = true;
  bool _isLoading = true;
  
  @override
  void initState() {
    super.initState();
    _loadSettings();
  }
  
  Future<void> _loadSettings() async {
    try {
      final response = await _dio.get(
        'https://your-server.com/notifications/settings',
        options: Options(
          headers: {'Authorization': 'Bearer ${await getAccessToken()}'},
        ),
      );
      
      setState(() {
        _enableAll = response.data['enable_all'];
        _enablePostComment = response.data['enable_post_comment'];
        _enableCommentReply = response.data['enable_comment_reply'];
        _enableChatMessage = response.data['enable_chat_message'];
        _isLoading = false;
      });
    } catch (e) {
      print('설정 로드 실패: $e');
      setState(() => _isLoading = false);
    }
  }
  
  Future<void> _updateSettings(Map<String, bool> updates) async {
    try {
      await _dio.put(
        'https://your-server.com/notifications/settings',
        data: updates,
        options: Options(
          headers: {'Authorization': 'Bearer ${await getAccessToken()}'},
        ),
      );
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('설정이 저장되었습니다')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('설정 저장 실패')),
      );
    }
  }
  
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text('알림 설정')),
        body: Center(child: CircularProgressIndicator()),
      );
    }
    
    return Scaffold(
      appBar: AppBar(title: Text('알림 설정')),
      body: ListView(
        children: [
          SwitchListTile(
            title: Text('전체 알림'),
            subtitle: Text('모든 알림을 받습니다'),
            value: _enableAll,
            onChanged: (value) {
              setState(() => _enableAll = value);
              _updateSettings({'enable_all': value});
            },
          ),
          Divider(),
          SwitchListTile(
            title: Text('게시글 댓글 알림'),
            subtitle: Text('내 게시글에 댓글이 달리면 알림'),
            value: _enablePostComment,
            onChanged: _enableAll ? (value) {
              setState(() => _enablePostComment = value);
              _updateSettings({'enable_post_comment': value});
            } : null,
          ),
          SwitchListTile(
            title: Text('댓글 답글 알림'),
            subtitle: Text('내 댓글에 답글이 달리면 알림'),
            value: _enableCommentReply,
            onChanged: _enableAll ? (value) {
              setState(() => _enableCommentReply = value);
              _updateSettings({'enable_comment_reply': value});
            } : null,
          ),
          SwitchListTile(
            title: Text('채팅 메시지 알림'),
            subtitle: Text('새 채팅 메시지가 오면 알림'),
            value: _enableChatMessage,
            onChanged: _enableAll ? (value) {
              setState(() => _enableChatMessage = value);
              _updateSettings({'enable_chat_message': value});
            } : null,
          ),
        ],
      ),
    );
  }
  
  Future<String> getAccessToken() async {
    // SharedPreferences에서 토큰 가져오기
    return 'your_jwt_token';
  }
}
```

---

### 5. 알림 히스토리 화면

#### `screens/notification_history_screen.dart`
```dart
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

class NotificationHistoryScreen extends StatefulWidget {
  @override
  _NotificationHistoryScreenState createState() => _NotificationHistoryScreenState();
}

class _NotificationHistoryScreenState extends State<NotificationHistoryScreen> {
  final Dio _dio = Dio();
  final ScrollController _scrollController = ScrollController();
  
  List<dynamic> _notifications = [];
  int _currentPage = 1;
  int _totalPages = 1;
  bool _isLoading = false;
  bool _hasMore = true;
  
  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _scrollController.addListener(_onScroll);
  }
  
  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      if (!_isLoading && _hasMore) {
        _loadNotifications();
      }
    }
  }
  
  Future<void> _loadNotifications() async {
    if (_isLoading) return;
    
    setState(() => _isLoading = true);
    
    try {
      final response = await _dio.get(
        'https://your-server.com/notifications/history',
        queryParameters: {
          'page': _currentPage,
          'limit': 20,
        },
        options: Options(
          headers: {'Authorization': 'Bearer ${await getAccessToken()}'},
        ),
      );
      
      setState(() {
        _notifications.addAll(response.data['notifications']);
        _totalPages = response.data['pagination']['total_pages'];
        _currentPage++;
        _hasMore = _currentPage <= _totalPages;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      print('알림 로드 실패: $e');
    }
  }
  
  Future<void> _markAsRead(int notificationId) async {
    try {
      await _dio.put(
        'https://your-server.com/notifications/$notificationId/read',
        options: Options(
          headers: {'Authorization': 'Bearer ${await getAccessToken()}'},
        ),
      );
      
      setState(() {
        final index = _notifications.indexWhere((n) => n['id'] == notificationId);
        if (index != -1) {
          _notifications[index]['is_read'] = true;
        }
      });
    } catch (e) {
      print('읽음 처리 실패: $e');
    }
  }
  
  Future<void> _markAllAsRead() async {
    try {
      await _dio.put(
        'https://your-server.com/notifications/read-all',
        options: Options(
          headers: {'Authorization': 'Bearer ${await getAccessToken()}'},
        ),
      );
      
      setState(() {
        for (var notification in _notifications) {
          notification['is_read'] = true;
        }
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('모든 알림을 읽음 처리했습니다')),
      );
    } catch (e) {
      print('전체 읽음 처리 실패: $e');
    }
  }
  
  void _handleNotificationTap(dynamic notification) {
    // 읽음 처리
    if (!notification['is_read']) {
      _markAsRead(notification['id']);
    }
    
    // 타입별 화면 이동
    final type = notification['data']['type'];
    switch (type) {
      case 'post_comment':
      case 'comment_reply':
        Navigator.pushNamed(context, '/post-detail', arguments: {
          'postId': notification['data']['post_id'],
        });
        break;
      case 'chat_message':
        Navigator.pushNamed(context, '/chat-room', arguments: {
          'roomId': notification['data']['chat_room_id'],
        });
        break;
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('알림'),
        actions: [
          IconButton(
            icon: Icon(Icons.done_all),
            tooltip: '모두 읽음',
            onPressed: _markAllAsRead,
          ),
        ],
      ),
      body: _notifications.isEmpty && !_isLoading
          ? Center(child: Text('알림이 없습니다'))
          : ListView.builder(
              controller: _scrollController,
              itemCount: _notifications.length + (_hasMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _notifications.length) {
                  return Center(child: CircularProgressIndicator());
                }
                
                final notification = _notifications[index];
                return ListTile(
                  leading: Icon(
                    notification['is_read'] 
                        ? Icons.notifications_outlined 
                        : Icons.notifications_active,
                    color: notification['is_read'] ? Colors.grey : Colors.blue,
                  ),
                  title: Text(
                    notification['title'],
                    style: TextStyle(
                      fontWeight: notification['is_read'] 
                          ? FontWeight.normal 
                          : FontWeight.bold,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(notification['body']),
                      SizedBox(height: 4),
                      Text(
                        _formatTime(notification['sent_at']),
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                  onTap: () => _handleNotificationTap(notification),
                );
              },
            ),
    );
  }
  
  String _formatTime(String timestamp) {
    final dateTime = DateTime.parse(timestamp);
    final now = DateTime.now();
    final difference = now.difference(dateTime);
    
    if (difference.inMinutes < 1) return '방금 전';
    if (difference.inHours < 1) return '${difference.inMinutes}분 전';
    if (difference.inDays < 1) return '${difference.inHours}시간 전';
    if (difference.inDays < 7) return '${difference.inDays}일 전';
    
    return '${dateTime.year}-${dateTime.month}-${dateTime.day}';
  }
  
  Future<String> getAccessToken() async {
    return 'your_jwt_token';
  }
  
  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }
}
```

---

## 푸시 알림 타입

### 1. 게시글 댓글 알림 (`post_comment`)

**발송 조건**: 내가 작성한 게시글에 다른 사용자가 댓글 작성

**알림 예시**
```json
{
  "notification": {
    "title": "새 댓글",
    "body": "홍길동님이 '과제 질문입니다' 게시글에 댓글을 남겼습니다."
  },
  "data": {
    "type": "post_comment",
    "post_id": "456",
    "comment_id": "789"
  }
}
```

**화면 이동**: 게시글 상세 → 해당 댓글로 스크롤

---

### 2. 댓글 답글 알림 (`comment_reply`)

**발송 조건**: 내가 작성한 댓글에 다른 사용자가 답글 작성

**알림 예시**
```json
{
  "notification": {
    "title": "새 답글",
    "body": "김철수님이 내 댓글에 답글을 남겼습니다: '과제 질문입니다'"
  },
  "data": {
    "type": "comment_reply",
    "post_id": "456",
    "comment_id": "789",
    "reply_id": "790"
  }
}
```

**화면 이동**: 게시글 상세 → 해당 대댓글로 스크롤

---

### 3. 채팅 메시지 알림 (`chat_message`)

**발송 조건**: 
- 채팅 상대방이 메시지 전송
- 내가 **백그라운드 상태**일 때 (WebSocket 연결 끊김 상태)

**알림 예시**
```json
{
  "notification": {
    "title": "김철수",
    "body": "안녕하세요! 프로젝트 관련 질문이 있습니다."
  },
  "data": {
    "type": "chat_message",
    "chat_room_id": "101",
    "sender_id": "20211111"
  }
}
```

**화면 이동**: 채팅방 상세

**참고**: 
- 채팅 앱이 **포그라운드**일 때는 WebSocket으로만 수신 (FCM 미발송)
- 배터리 절약 및 중복 알림 방지

---

## 오류 코드

### HTTP 상태 코드

| 코드 | 메시지 | 설명 |
|------|--------|------|
| **200** | OK | 요청 성공 |
| **400** | Bad Request | 필수 파라미터 누락 또는 잘못된 형식 |
| **401** | Unauthorized | JWT 토큰 없음 또는 만료됨 |
| **403** | Forbidden | 학생이 아닌 사용자의 접근 (role ≠ 1) |
| **404** | Not Found | 존재하지 않는 리소스 (알림 ID 등) |
| **500** | Internal Server Error | 서버 내부 오류 |

### 에러 응답 예시

**400 Bad Request**
```json
{
  "message": "device_token is required"
}
```

**401 Unauthorized**
```json
{
  "message": "Invalid or expired token"
}
```

**403 Forbidden**
```json
{
  "message": "Access forbidden: Students only"
}
```

**404 Not Found**
```json
{
  "message": "Notification not found"
}
```

---

## 예제 코드

### Dio 기본 설정

```dart
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiClient {
  static final Dio dio = Dio(
    BaseOptions(
      baseUrl: 'https://your-server.com',
      connectTimeout: Duration(seconds: 10),
      receiveTimeout: Duration(seconds: 10),
    ),
  );
  
  static Future<void> initialize() async {
    // 인터셉터 추가 (JWT 자동 첨부)
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString('access_token');
        
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        
        return handler.next(options);
      },
      onError: (error, handler) async {
        if (error.response?.statusCode == 401) {
          // JWT 만료 시 리프레시 토큰으로 갱신
          // await refreshAccessToken();
          // retry request...
        }
        return handler.next(error);
      },
    ));
  }
}
```

### 전체 통합 예제

```dart
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

// Top-level 백그라운드 핸들러
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print('📩 백그라운드 메시지: ${message.notification?.title}');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Firebase 초기화
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  
  // API 클라이언트 초기화
  await ApiClient.initialize();
  
  runApp(MyApp());
}

class MyApp extends StatefulWidget {
  @override
  _MyAppState createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  
  @override
  void initState() {
    super.initState();
    _setupFCM();
  }
  
  Future<void> _setupFCM() async {
    // 1. 권한 요청
    NotificationSettings settings = await FirebaseMessaging.instance.requestPermission();
    
    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      // 2. FCM 토큰 발급
      String? token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await _registerFCMToken(token);
      }
      
      // 3. 포그라운드 메시지
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        _showNotificationDialog(message);
      });
      
      // 4. 백그라운드에서 알림 탭
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        _handleNotificationTap(message);
      });
      
      // 5. 종료 상태에서 알림 탭
      RemoteMessage? initialMessage = await FirebaseMessaging.instance.getInitialMessage();
      if (initialMessage != null) {
        _handleNotificationTap(initialMessage);
      }
    }
  }
  
  Future<void> _registerFCMToken(String token) async {
    try {
      await ApiClient.dio.post('/fcm/register', data: {
        'device_token': token,
        'device_type': Platform.isIOS ? 'ios' : 'android',
      });
      print('✅ FCM 토큰 등록 성공');
    } catch (e) {
      print('❌ FCM 토큰 등록 실패: $e');
    }
  }
  
  void _showNotificationDialog(RemoteMessage message) {
    showDialog(
      context: navigatorKey.currentContext!,
      builder: (context) => AlertDialog(
        title: Text(message.notification?.title ?? '알림'),
        content: Text(message.notification?.body ?? ''),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _handleNotificationTap(message);
            },
            child: Text('보기'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('닫기'),
          ),
        ],
      ),
    );
  }
  
  void _handleNotificationTap(RemoteMessage message) {
    final type = message.data['type'];
    
    switch (type) {
      case 'post_comment':
      case 'comment_reply':
        navigatorKey.currentState?.pushNamed(
          '/post-detail',
          arguments: {'postId': message.data['post_id']},
        );
        break;
      case 'chat_message':
        navigatorKey.currentState?.pushNamed(
          '/chat-room',
          arguments: {'roomId': message.data['chat_room_id']},
        );
        break;
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      routes: {
        '/': (context) => HomePage(),
        '/login': (context) => LoginPage(),
        '/post-detail': (context) => PostDetailPage(),
        '/chat-room': (context) => ChatRoomPage(),
        '/notifications': (context) => NotificationHistoryScreen(),
        '/notification-settings': (context) => NotificationSettingsScreen(),
      },
    );
  }
}
```

---

## 테스트 체크리스트

### 기본 기능
- [ ] 로그인 후 FCM 토큰이 자동으로 서버에 등록되는지 확인
- [ ] `/fcm/tokens` API로 등록된 토큰 목록을 확인할 수 있는지 테스트
- [ ] 로그아웃 시 FCM 토큰이 서버에서 삭제되는지 확인

### 알림 수신
- [ ] **포그라운드**: 앱 실행 중일 때 알림 수신 확인
- [ ] **백그라운드**: 앱이 백그라운드일 때 알림 수신 및 탭 동작 확인
- [ ] **종료 상태**: 앱 종료 후 알림 탭으로 앱 실행 확인

### 알림 타입별 테스트
- [ ] 게시글 댓글 알림 → 게시글 상세 화면 이동
- [ ] 댓글 답글 알림 → 게시글 상세 화면 이동
- [ ] 채팅 메시지 알림 → 채팅방 화면 이동

### 알림 설정
- [ ] 전체 알림 끄기 → 모든 알림 수신 중지 확인
- [ ] 개별 알림 끄기 (댓글만 끄기 등) → 해당 알림만 수신 중지 확인
- [ ] 알림 설정 변경 후 서버에 정상 반영되는지 확인

### 알림 히스토리
- [ ] 받은 알림 목록 조회
- [ ] 페이지네이션 동작 (스크롤 시 추가 로드)
- [ ] 읽지 않은 알림만 필터링
- [ ] 알림 탭 시 읽음 처리 및 화면 이동
- [ ] 모두 읽음 처리 기능

---

## FAQ

### Q1. 한 학생이 여러 디바이스에 로그인하면 모든 디바이스에 알림이 가나요?
❌ **아니요, 가장 최근에 로그인한 기기에만 알림이 발송됩니다.**
- 한 학생당 **하나의 FCM 토큰만 유지**
- 새 기기에서 로그인 → 이전 기기의 토큰 자동 삭제
- 예시: 핸드폰 로그인 후 태블릿 로그인 → 핸드폰은 알림 수신 중지

### Q2. 로그아웃하면 자동으로 토큰이 삭제되나요?
- `/logout` 요청 시 `device_token` 파라미터를 포함하면 자동 삭제

### Q3. FCM 토큰이 갱신되면 어떻게 처리하나요?
✅ **자동으로 재등록됩니다.**
```dart
FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
  registerFCMToken(newToken);  // 자동 재등록
});
```

### Q4. 채팅 메시지는 항상 FCM으로 오나요?
❌ **아닙니다.**
- **포그라운드** (채팅 앱 실행 중): WebSocket으로만 수신 (FCM 미발송)
- **백그라운드** (채팅 앱 종료/백그라운드): FCM으로 발송

### Q5. 알림을 읽지 않으면 언제까지 보관되나요?
✅ **무기한 보관됩니다.**
- 읽음 여부와 관계없이 서버에 영구 저장
- 삭제 기능은 현재 미제공

### Q6. 60일 미사용 토큰은 어떻게 삭제되나요?
✅ **자동 정리됩니다.**
- 매일 새벽 3시에 스케줄러 실행
- `last_used_at`이 60일 이전인 토큰 자동 삭제
- 삭제된 토큰으로는 알림 발송 불가

### Q7. 교수나 직원이 FCM API를 호출하면 어떻게 되나요?
❌ **403 Forbidden 반환**
```json
{
  "message": "Access forbidden: Students only"
}
```

---


