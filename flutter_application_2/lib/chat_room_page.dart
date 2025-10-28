import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'models/chat_models.dart';

class ChatRoomPage extends StatefulWidget {
  final int roomId;
  final String roomTitle;

  const ChatRoomPage({
    super.key,
    required this.roomId,
    required this.roomTitle,
  });

  @override
  State<ChatRoomPage> createState() => _ChatRoomPageState();
}

class _ChatRoomPageState extends State<ChatRoomPage> {
  final _storage = const FlutterSecureStorage();
  final String _baseUrl = 'http://lcsvictory.cloud:5250';
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  
  List<ChatMessage> _messages = [];
  bool _isLoading = true;
  bool _isPartnerLeft = false;
  IO.Socket? _socket;
  String? _myStudentNumber;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    _myStudentNumber = await _storage.read(key: 'student_number');
    await _loadMessages();
    await _markAsRead();
    await _connectSocket();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _socket?.disconnect();
    _socket?.dispose();
    super.dispose();
  }

  // 메시지 목록 로드
  Future<void> _loadMessages() async {
    try {
      final accessToken = await _storage.read(key: 'access_token');
      if (accessToken == null) return;

      final response = await http.get(
        Uri.parse('$_baseUrl/chat/rooms/${widget.roomId}/messages'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final messages = (data['messages'] as List)
            .map((msg) => ChatMessage.fromJson(msg))
            .toList();
        
        if (mounted) {
          setState(() {
            _messages = messages;
            _isPartnerLeft = data['is_partner_left'] ?? false;
            _isLoading = false;
          });
          
          // 스크롤을 최하단으로
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients) {
              _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
            }
          });
        }
      }
    } catch (e) {
      print('메시지 로드 에러: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // 메시지 읽음 처리
  Future<void> _markAsRead() async {
    try {
      final accessToken = await _storage.read(key: 'access_token');
      if (accessToken == null) return;

      await http.put(
        Uri.parse('$_baseUrl/chat/rooms/${widget.roomId}/read'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      );
    } catch (e) {
      print('읽음 처리 에러: $e');
    }
  }

  // Socket 연결
  Future<void> _connectSocket() async {
    try {
      final accessToken = await _storage.read(key: 'access_token');
      if (accessToken == null) return;

      _socket = IO.io(_baseUrl, <String, dynamic>{
        'transports': ['websocket'],
        'autoConnect': false,
        'auth': {'token': accessToken},
      });

      _socket!.connect();

      _socket!.on('connect', (_) {
        print('Socket 연결됨');
        _socket!.emit('join_room', {'room_id': widget.roomId});
      });

      _socket!.on('receive_message', (data) {
        final message = ChatMessage.fromJson(data);
        if (mounted) {
          setState(() {
            _messages.add(message);
          });
          
          // 스크롤을 최하단으로
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients) {
              _scrollController.animateTo(
                _scrollController.position.maxScrollExtent,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            }
          });
          
          // 읽음 처리
          _markAsRead();
        }
      });

      _socket!.on('message_read', (data) {
        final messageIds = List<int>.from(data['message_ids']);
        if (mounted) {
          setState(() {
            for (var message in _messages) {
              if (messageIds.contains(message.id)) {
                _messages[_messages.indexOf(message)] = ChatMessage(
                  id: message.id,
                  senderId: message.senderId,
                  content: message.content,
                  isRead: true,
                  createdAt: message.createdAt,
                  isMine: message.isMine,
                );
              }
            }
          });
        }
      });

      _socket!.on('disconnect', (_) {
        print('Socket 연결 끊김');
      });
    } catch (e) {
      print('Socket 연결 에러: $e');
    }
  }

  // 메시지 전송
  void _sendMessage() {
    final content = _messageController.text.trim();
    if (content.isEmpty || _socket == null || _isPartnerLeft) return;

    _socket!.emit('send_message', {
      'room_id': widget.roomId,
      'content': content,
    });

    _messageController.clear();
  }

  // 채팅방 나가기
  Future<void> _leaveRoom() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('채팅방 나가기'),
        content: const Text('채팅방을 나가시겠습니까?\n나가면 다시 입장할 수 없습니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('나가기'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final accessToken = await _storage.read(key: 'access_token');
      if (accessToken == null) return;

      final response = await http.delete(
        Uri.parse('$_baseUrl/chat/rooms/${widget.roomId}/leave'),
        headers: {
          'Authorization': 'Bearer $accessToken',
        },
      );

      if (response.statusCode == 200) {
        if (mounted) {
          Navigator.pop(context, true); // 채팅방 목록으로 돌아가며 새로고침 신호
        }
      }
    } catch (e) {
      print('채팅방 나가기 에러: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.roomTitle),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'leave') {
                _leaveRoom();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'leave',
                child: Text('채팅방 나가기'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 메시지 목록
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final message = _messages[index];
                      final showDate = index == 0 ||
                          _messages[index - 1].getDateDisplay() !=
                              message.getDateDisplay();
                      
                      return Column(
                        children: [
                          if (showDate) _buildDateDivider(message.getDateDisplay()),
                          _buildMessageBubble(message),
                        ],
                      );
                    },
                  ),
          ),
          
          // 상대방이 나간 경우 안내 메시지
          if (_isPartnerLeft)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              color: Colors.grey[200],
              child: const Text(
                '상대방이 채팅방을 나갔습니다.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.black54,
                ),
              ),
            ),
          
          // 메시지 입력
          _buildMessageInput(),
        ],
      ),
    );
  }

  // 날짜 구분선
  Widget _buildDateDivider(String date) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              date,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.black54,
              ),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }

  // 메시지 버블
  Widget _buildMessageBubble(ChatMessage message) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            message.isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (message.isMine && !message.isRead)
            Padding(
              padding: const EdgeInsets.only(right: 4, bottom: 2),
              child: const Text(
                '1',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          
          Column(
            crossAxisAlignment: message.isMine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.7,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: message.isMine
                      ? const Color(0xFF1565C0)
                      : const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  message.content,
                  style: TextStyle(
                    fontSize: 15,
                    color: message.isMine ? Colors.white : Colors.black87,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                message.getTimeDisplay(),
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.black45,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 메시지 입력창
  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              enabled: !_isPartnerLeft,
              decoration: InputDecoration(
                hintText: _isPartnerLeft ? '' : '메시지 입력...',
                filled: true,
                fillColor: const Color(0xFFF3F4F6),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
              maxLines: null,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.send),
            onPressed: _isPartnerLeft ? null : _sendMessage,
            color: const Color(0xFF1565C0),
          ),
        ],
      ),
    );
  }
}
