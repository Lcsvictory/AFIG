import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../utils/storage.dart';

const String baseUrl = 'http://lcsvictory.cloud:5250';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  final Dio _dio = Dio();

  bool _enableAll = true;
  bool _enablePostComment = true;
  bool _enableCommentReply = true;
  bool _enableChatMessage = true;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      print('📥 [알림 설정] 로드 중...');
      final accessToken = await secureStorage.read(key: accessTokenKey);

      if (accessToken == null) {
        _showErrorSnackBar('Access Token이 없습니다');
        setState(() => _isLoading = false);
        return;
      }

      final response = await _dio.get(
        '$baseUrl/notifications/settings',
        options: Options(
          headers: {
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json',
          },
        ),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        // API 응답 구조: { success: true, data: { enable_all: bool, ... } }
        final data = response.data['data'] ?? response.data;
        
        setState(() {
          _enableAll = data['enable_all'] ?? true;
          _enablePostComment = data['enable_post_comment'] ?? true;
          _enableCommentReply = data['enable_comment_reply'] ?? true;
          _enableChatMessage = data['enable_chat_message'] ?? true;
          _isLoading = false;
        });
        print('✅ [알림 설정] 로드 완료');
      } else {
        throw Exception('응답 코드: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('❌ [알림 설정] 로드 실패: $e');
      _showErrorSnackBar('설정 로드 실패: ${e.message}');
      setState(() => _isLoading = false);
    } catch (e) {
      print('❌ [알림 설정] 로드 실패: $e');
      _showErrorSnackBar('설정 로드 중 오류 발생');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateSettings(Map<String, bool> updates) async {
    if (_isSaving) return;

    setState(() => _isSaving = true);

    try {
      print('📤 [알림 설정] 업데이트 중: $updates');
      final accessToken = await secureStorage.read(key: accessTokenKey);

      if (accessToken == null) {
        _showErrorSnackBar('Access Token이 없습니다');
        return;
      }

      final response = await _dio.put(
        '$baseUrl/notifications/settings',
        data: updates,
        options: Options(
          headers: {
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json',
          },
        ),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        print('✅ [알림 설정] 업데이트 성공');
        // _showSuccessSnackBar('설정이 저장되었습니다');
      } else {
        throw Exception('응답 코드: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('❌ [알림 설정] 업데이트 실패: $e');
      _showErrorSnackBar('설정 저장 실패: ${e.message}');
    } catch (e) {
      print('❌ [알림 설정] 업데이트 실패: $e');
      _showErrorSnackBar('설정 저장 중 오류 발생');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  // void _showSuccessSnackBar(String message) {
  //   if (mounted) {
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(
  //         content: Text(message),
  //         backgroundColor: Colors.green,
  //         duration: const Duration(seconds: 2),
  //       ),
  //     );
  //   }
  // }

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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('알림 설정')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('알림 설정')),
      body: ListView(
        children: [
          // 전체 알림 토글
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Card(
              child: SwitchListTile(
                title: const Text(
                  '전체 알림',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                subtitle: const Text('모든 알림을 수신합니다'),
                value: _enableAll,
                onChanged: (_isSaving)
                    ? null
                    : (value) {
                        setState(() => _enableAll = value);
                        _updateSettings({'enable_all': value});
                      },
                activeColor: const Color(0xFF1565C0),
              ),
            ),
          ),

          // 전체 알림이 활성화되어 있을 때만 개별 설정 표시
          if (_enableAll) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Text(
                '알림 종류',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Column(
                children: [
                  // 게시글 댓글 알림
                  SwitchListTile(
                    title: const Text('게시글 댓글 알림'),
                    subtitle: const Text('내 게시글에 댓글이 달리면 알림'),
                    value: _enablePostComment,
                    onChanged: (_isSaving)
                        ? null
                        : (value) {
                            setState(() => _enablePostComment = value);
                            _updateSettings({'enable_post_comment': value});
                          },
                    activeColor: const Color(0xFF1565C0),
                  ),
                  const Divider(height: 0),

                  // 댓글 대댓글 알림
                  SwitchListTile(
                    title: const Text('댓글 대댓글 알림'),
                    subtitle: const Text('내 댓글에 답글이 달리면 알림'),
                    value: _enableCommentReply,
                    onChanged: (_isSaving)
                        ? null
                        : (value) {
                            setState(() => _enableCommentReply = value);
                            _updateSettings({'enable_comment_reply': value});
                          },
                    activeColor: const Color(0xFF1565C0),
                  ),
                  const Divider(height: 0),

                  // 채팅 메시지 알림
                  SwitchListTile(
                    title: const Text('채팅 메시지 알림'),
                    subtitle: const Text('새 채팅 메시지가 오면 알림'),
                    value: _enableChatMessage,
                    onChanged: (_isSaving)
                        ? null
                        : (value) {
                            setState(() => _enableChatMessage = value);
                            _updateSettings({'enable_chat_message': value});
                          },
                    activeColor: const Color(0xFF1565C0),
                  ),
                ],
              ),
            ),
          ] else
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(16.0),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '전체 알림이 비활성화되어 있습니다.\n개별 설정을 하려면 전체 알림을 활성화해주세요.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              ),
            ),

          // 저장 상태 표시
          if (_isSaving)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 8),
                  Text('저장 중...'),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
