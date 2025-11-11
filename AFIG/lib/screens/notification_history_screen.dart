import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../utils/storage.dart';
import '../post_detail_page.dart';
import '../chat_room_page.dart';

const String baseUrl = 'http://lcsvictory.cloud:5250';

class NotificationHistoryScreen extends StatefulWidget {
  const NotificationHistoryScreen({super.key});

  @override
  State<NotificationHistoryScreen> createState() => _NotificationHistoryScreenState();
}

class _NotificationHistoryScreenState extends State<NotificationHistoryScreen> {
  final Dio _dio = Dio();
  final ScrollController _scrollController = ScrollController();

  List<dynamic> _notifications = [];
  int _currentPage = 1;
  int _totalPages = 1;
  bool _isLoading = false;
  bool _hasMore = true;
  int _unreadCount = 0;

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
      print('📥 [알림 히스토리] 로드 중 (페이지: $_currentPage)...');
      final accessToken = await secureStorage.read(key: accessTokenKey);

      if (accessToken == null) {
        _showErrorSnackBar('Access Token이 없습니다');
        setState(() => _isLoading = false);
        return;
      }

      final response = await _dio.get(
        '$baseUrl/notifications/history',
        queryParameters: {
          'page': _currentPage,
          'limit': 20,
          'unread_only': true,
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json',
          },
        ),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        // API 응답 구조: { notifications: [], pagination: {} }
        final List<dynamic> newNotifications = response.data['notifications'] ?? [];
        final pagination = response.data['pagination'] ?? {};

        setState(() {
          if (_currentPage == 1) {
            _notifications = newNotifications;
          } else {
            _notifications.addAll(newNotifications);
          }
          // API는 snake_case 사용: total_pages
          _totalPages = pagination['total_pages'] ?? 1;
          _currentPage++;
          _hasMore = _currentPage <= _totalPages;
          _isLoading = false;
          
          // 미읽은 알림 개수 계산
          _unreadCount = _notifications.where((n) => n['is_read'] == false).length;
        });

        print('✅ [알림 히스토리] 로드 완료 - ${newNotifications.length}개');
      } else {
        throw Exception('응답 코드: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('❌ [알림 히스토리] 로드 실패: $e');
      _showErrorSnackBar('알림 로드 실패: ${e.message}');
      setState(() => _isLoading = false);
    } catch (e) {
      print('❌ [알림 히스토리] 로드 실패: $e');
      _showErrorSnackBar('알림 로드 중 오류 발생');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _markAsRead(int notificationId) async {
    try {
      print('📤 [알림] 읽음 처리 중: $notificationId');
      final accessToken = await secureStorage.read(key: accessTokenKey);

      if (accessToken == null) {
        _showErrorSnackBar('Access Token이 없습니다');
        return;
      }

      final response = await _dio.put(
        '$baseUrl/notifications/$notificationId/read',
        options: Options(
          headers: {
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json',
          },
        ),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        setState(() {
          final index = _notifications.indexWhere((n) => n['id'] == notificationId);
          if (index != -1) {
            _notifications[index]['is_read'] = true;
            _unreadCount = _notifications.where((n) => n['is_read'] == false).length;
          }
        });
        print('✅ [알림] 읽음 처리 완료');
      } else {
        throw Exception('응답 코드: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('❌ [알림] 읽음 처리 실패: $e');
    } catch (e) {
      print('❌ [알림] 읽음 처리 실패: $e');
    }
  }

  Future<void> _markAllAsRead() async {
    try {
      print('📤 [알림] 모두 읽음 처리 중...');
      final accessToken = await secureStorage.read(key: accessTokenKey);

      if (accessToken == null) {
        _showErrorSnackBar('Access Token이 없습니다');
        return;
      }

      final response = await _dio.put(
        '$baseUrl/notifications/read-all',
        options: Options(
          headers: {
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json',
          },
        ),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        setState(() {
          for (var notification in _notifications) {
            notification['is_read'] = true;
          }
          _unreadCount = 0;
        });

        _showSuccessSnackBar('모든 알림을 읽음 처리했습니다');
        print('✅ [알림] 모두 읽음 처리 완료');
      } else {
        throw Exception('응답 코드: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('❌ [알림] 모두 읽음 처리 실패: $e');
    } catch (e) {
      print('❌ [알림] 모두 읽음 처리 실패: $e');
    }
  }

  void _handleNotificationTap(dynamic notification) {
    // 읽음 처리
    if (!notification['is_read']) {
      _markAsRead(notification['id']);
    }

    // 타입별 화면 이동
    final data = notification['data'] ?? {};
    final type = data['type'];

    switch (type) {
      case 'post_comment':
      case 'comment_reply':
        final postId = data['post_id'];
        if (postId != null) {
          print('📍 [네비게이션] 게시글 상세로 이동: $postId');
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PostDetailPage(postId: int.parse(postId.toString())),
            ),
          );
        } else {
          print('⚠️ [네비게이션] post_id가 없습니다');
        }
        break;

      case 'chat_message':
        final chatRoomId = data['chat_room_id'];
        final roomTitle = data['room_title'] ?? '채팅방';
        if (chatRoomId != null) {
          print('📍 [네비게이션] 채팅방으로 이동: $chatRoomId');
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChatRoomPage(
                roomId: int.parse(chatRoomId.toString()),
                roomTitle: roomTitle.toString(),
              ),
            ),
          );
        } else {
          print('⚠️ [네비게이션] chat_room_id가 없습니다');
        }
        break;

      default:
        print('⚠️ [네비게이션] 알 수 없는 타입: $type');
    }
  }

  void _showSuccessSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _showErrorSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  String _formatTime(String timestamp) {
    try {
      final dateTime = DateTime.parse(timestamp);
      final now = DateTime.now();
      final difference = now.difference(dateTime);

      if (difference.inMinutes < 1) return '방금 전';
      if (difference.inHours < 1) return '${difference.inMinutes}분 전';
      if (difference.inDays < 1) return '${difference.inHours}시간 전';
      if (difference.inDays < 7) return '${difference.inDays}일 전';

      return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')}';
    } catch (e) {
      return timestamp;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _unreadCount > 0
            ? Text('알림 ($_unreadCount)')
            : const Text('알림'),
        actions: [
          if (_unreadCount > 0)
            IconButton(
              icon: const Icon(Icons.done_all),
              tooltip: '모두 읽음',
              onPressed: _markAllAsRead,
            ),
        ],
      ),
      body: _notifications.isEmpty && !_isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.notifications_off,
                    size: 64,
                    color: Colors.grey[300],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '알림이 없습니다',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: () async {
                _currentPage = 1;
                _notifications.clear();
                await _loadNotifications();
              },
              child: ListView.builder(
                controller: _scrollController,
                itemCount: _notifications.length + (_hasMore ? 1 : 0),
                itemBuilder: (context, index) {
                  // 로딩 인디케이터
                  if (index == _notifications.length) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: _isLoading
                            ? const CircularProgressIndicator()
                            : const SizedBox.shrink(),
                      ),
                    );
                  }

                  final notification = _notifications[index];
                  final isRead = notification['is_read'] == true;

                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    color: isRead ? Colors.white : Colors.blue[50],
                    child: ListTile(
                      leading: Icon(
                        isRead ? Icons.notifications_outlined : Icons.notifications_active,
                        color: isRead ? Colors.grey : const Color(0xFF1565C0),
                      ),
                      title: Text(
                        notification['title'] ?? '알림',
                        style: TextStyle(
                          fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            notification['body'] ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _formatTime(notification['sent_at'] ?? ''),
                            style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                          ),
                        ],
                      ),
                      trailing: isRead
                          ? null
                          : Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFF1565C0),
                              ),
                            ),
                      onTap: () => _handleNotificationTap(notification),
                    ),
                  );
                },
              ),
            ),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }
}
