import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'models/chat_models.dart';
import 'utils/storage.dart'; // 전역 storage 사용

class ChatRoomPage extends StatefulWidget {
  final int? roomId;  // null이면 아직 생성되지 않은 임시 채팅방
  final String roomTitle;
  
  // 채팅방 생성 시 필요한 정보 (roomId가 null일 때만 사용)
  final String? partnerId;
  final int? postId;
  final int? commentId;

  const ChatRoomPage({
    super.key,
    this.roomId,  // optional로 변경
    required this.roomTitle,
    this.partnerId,
    this.postId,
    this.commentId,
  });

  @override
  State<ChatRoomPage> createState() => ChatRoomPageState();
}

class ChatRoomPageState extends State<ChatRoomPage> with WidgetsBindingObserver {
  final String _baseUrl = 'http://lcsvictory.cloud:5250';
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  
  List<ChatMessage> _messages = [];
  bool _isLoading = true;
  bool _isPartnerLeft = false;
  IO.Socket? _socket;
  String? _myStudentNumber;
  
  // 🆕 동적으로 관리되는 roomId (임시 채팅방이면 null → 첫 메시지 전송 시 업데이트)
  int? _currentRoomId;
  bool _isCreatingRoom = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this); // 앱 생명주기 감지
    _currentRoomId = widget.roomId;  // 초기값 설정
    _initialize();
  }

  Future<void> _initialize() async {
    _myStudentNumber = await secureStorage.read(key: studentNumberKey);
    
    // 🆕 임시 채팅방이면 빈 화면으로 시작
    if (_currentRoomId == null) {
      print('🆕 [채팅방] 임시 채팅방 모드 - 첫 메시지 전송 시 서버에 생성됨');
      setState(() {
        _isLoading = false;
        _messages = [];
      });
      return;
    }
    
    // 기존 채팅방이면 정상 로드
    print('📂 [채팅방] 기존 채팅방 로드 - roomId: $_currentRoomId');
    await _loadMessages();
    await _markAsRead();
    await _connectSocket();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _messageController.dispose();
    _scrollController.dispose();
    _disconnectSocket();
    super.dispose();
  }

  // Public refresh 메서드 (외부에서 호출 가능)
  Future<void> refreshMessages() async {
    print('🔄 [채팅방] 외부에서 새로고침 요청');
    await _loadMessages();
    await _markAsRead();
  }

  // 앱 생명주기 변화 감지
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      // 백그라운드로 전환되면 즉시 소켓 연결 끊기
      print('🔴 [생명주기] 백그라운드 전환 감지 - 소켓 연결 즉시 종료');
      _disconnectSocket();
    } else if (state == AppLifecycleState.resumed) {
      // 포그라운드로 돌아오면 메시지 목록 새로고침 후 소켓 재연결
      print('🟢 [생명주기] 포그라운드 복귀 - 메시지 새로고침 및 소켓 재연결');
      _loadMessages().then((_) {
        // 메시지 로드 완료 후 소켓 재연결 및 읽음 처리
        _connectSocket();
        _markAsRead();
      });
    }
  }

  // 소켓 연결 끊기 (별도 메서드로 분리)
  void _disconnectSocket() {
    if (_socket != null) {
      print('🔌 Socket 연결 끊기 시작');
      try {
        _socket!.disconnect();
        _socket!.dispose();
        _socket = null;
        print('✅ Socket 연결 끊기 완료');
      } catch (e) {
        print('⚠️ Socket 연결 끊기 중 에러 (무시 가능): $e');
        _socket = null; // 에러가 발생해도 null로 설정
      }
    }
  }

  // 메시지 목록 로드
  Future<void> _loadMessages() async {
    // 🆕 임시 채팅방이면 스킵
    if (_currentRoomId == null) {
      print('⚠️ [메시지 로드] 임시 채팅방 - 스킵');
      return;
    }
    
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      final response = await http.get(
        Uri.parse('$_baseUrl/chat/rooms/$_currentRoomId/messages'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final messages = (data['messages'] as List)
            .map((msg) => ChatMessage.fromJson(msg))
            .toList()
            .reversed  // 서버가 DESC로 보내므로 역순으로 표시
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
    // 🆕 임시 채팅방이면 스킵
    if (_currentRoomId == null) return;
    
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      await http.put(
        Uri.parse('$_baseUrl/chat/rooms/$_currentRoomId/read'),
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
    // 🆕 임시 채팅방이면 스킵
    if (_currentRoomId == null) {
      print('⚠️ [소켓 연결] 임시 채팅방 - 스킵');
      return;
    }
    
    try {
      // 기존 소켓이 있으면 먼저 연결 끊기
      _disconnectSocket();

      // 매번 최신 토큰 읽기
      print('📖 [DEBUG] Storage에서 토큰 읽기 시작...');
      print('📖 [DEBUG] Storage 인스턴스: ${secureStorage.hashCode}');
      print('📖 [DEBUG] 키: $accessTokenKey');
      
      final accessToken = await secureStorage.read(key: accessTokenKey);
      
      print('📖 [DEBUG] 읽은 토큰: ${accessToken ?? "NULL"}');
      if (accessToken != null) {
        print('📖 [DEBUG] 토큰 전체: $accessToken');
        // JWT 토큰 파싱하여 exp 확인
        try {
          final parts = accessToken.split('.');
          if (parts.length == 3) {
            final payload = parts[1];
            // Base64 디코딩 (패딩 추가)
            String normalizedPayload = payload.replaceAll('-', '+').replaceAll('_', '/');
            while (normalizedPayload.length % 4 != 0) {
              normalizedPayload += '=';
            }
            final decoded = utf8.decode(base64Decode(normalizedPayload));
            print('📖 [DEBUG] 토큰 페이로드: $decoded');
          }
        } catch (e) {
          print('⚠️ [DEBUG] 토큰 파싱 실패: $e');
        }
      }
      
      if (accessToken == null) {
        print('❌ Socket 연결 실패: 토큰이 없습니다');
        return;
      }

      print('🔑 Socket 연결 시도 - 토큰: ${accessToken.substring(0, 30)}...');

      // 새로운 소켓 생성 (매번 새 토큰으로)
      _socket = IO.io(_baseUrl, <String, dynamic>{
        'transports': ['websocket'],
        'autoConnect': false,
        'forceNew': true, // 강제로 새 연결 생성 (캐시 방지)
        'query': {'token': accessToken},  // ✅ query 사용
        'reconnection': false, // 자동 재연결 비활성화 (수동 제어)
      });

      _socket!.connect();

      _socket!.on('connect', (_) {
        print('✅ Socket 연결 성공');
        _socket!.emit('join_room', {'room_id': _currentRoomId});
      });

      _socket!.on('connect_error', (error) {
        // 백그라운드 전환 시 발생하는 네트워크 에러는 무시
        print('⚠️ Socket 연결 에러 (무시): $error');
      });

      _socket!.on('receive_message', (data) {
        print('📨 receive_message 이벤트 수신: $data');
        final message = ChatMessage.fromJson(data);
        
        // 자신이 보낸 메시지인 경우
        if (message.isMine) {
          print('📨 자신이 보낸 메시지 수신 - 임시 메시지를 실제 메시지로 교체');
          
          // 임시 메시지를 실제 서버 메시지로 교체
          if (mounted) {
            setState(() {
              // 가장 최근 메시지(임시 메시지)를 찾아서 교체
              for (int i = _messages.length - 1; i >= 0; i--) {
                if (_messages[i].isMine && _messages[i].content == message.content) {
                  _messages[i] = message;
                  print('📨 임시 메시지 교체 완료 - ID: ${message.id}');
                  break;
                }
              }
            });
          }
          return;
        }
        
        print('📨 상대방 메시지 추가: ${message.content}');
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

      _socket!.on('disconnect', (reason) {
        print('🔴 Socket 연결 끊김 - 이유: $reason');
      });

      _socket!.on('error', (error) {
        // 일반적인 에러도 무시 (백그라운드 전환 시 발생 가능)
        print('⚠️ Socket 에러 (무시): $error');
      });
    } catch (e) {
      print('⚠️ Socket 연결 중 예외 발생: $e');
    }
  }

  // 메시지 전송
  void _sendMessage() async {
    final content = _messageController.text.trim();
    if (content.isEmpty || _isPartnerLeft) return;

    print('📤 메시지 전송: $content');
    
    // 🆕 임시 채팅방이면 먼저 채팅방 생성
    if (_currentRoomId == null && !_isCreatingRoom) {
      await _createRoomAndSendFirstMessage(content);
      return;
    }
    
    // 채팅방 생성 중이면 전송 방지
    if (_isCreatingRoom) {
      print('⚠️ 채팅방 생성 중 - 메시지 전송 대기');
      return;
    }
    
    // 소켓이 없으면 전송 불가
    if (_socket == null) {
      print('⚠️ 소켓 연결 없음 - 메시지 전송 불가');
      return;
    }
    
    // Socket으로 전송
    _socket!.emit('send_message', {
      'room_id': _currentRoomId,
      'content': content,
    });

    // 즉시 UI에 추가 (낙관적 업데이트)
    final tempMessage = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch, // 임시 ID
      senderId: _myStudentNumber ?? '',
      content: content,
      isRead: false,
      createdAt: DateTime.now(),
      isMine: true,
    );
    
    if (mounted) {
      setState(() {
        _messages.add(tempMessage);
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
    }

    _messageController.clear();
  }
  
  // 🆕 채팅방 생성 후 첫 메시지 전송
  Future<void> _createRoomAndSendFirstMessage(String content) async {
    setState(() => _isCreatingRoom = true);
    
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) {
        throw Exception('인증 토큰이 없습니다');
      }

      print('🆕 [채팅방 생성] 서버에 채팅방 생성 요청');
      print('  - partner_id: ${widget.partnerId}');
      print('  - post_id: ${widget.postId}');
      print('  - comment_id: ${widget.commentId}');

      // 1. 서버에 채팅방 생성 요청
      final response = await http.post(
        Uri.parse('$_baseUrl/chat/rooms'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'partner_id': widget.partnerId,
          'post_id': widget.postId,
          if (widget.commentId != null) 'comment_id': widget.commentId,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final roomId = data['room_id'];
        
        print('✅ [채팅방 생성] 성공 - roomId: $roomId');
        
        // 2. roomId 업데이트
        setState(() {
          _currentRoomId = roomId;
          _isCreatingRoom = false;
        });
        
        // 3. 소켓 연결
        await _connectSocket();
        
        // 4. 첫 메시지 전송
        if (_socket != null) {
          _socket!.emit('send_message', {
            'room_id': _currentRoomId,
            'content': content,
          });
          
          // 5. UI에 메시지 추가
          final tempMessage = ChatMessage(
            id: DateTime.now().millisecondsSinceEpoch,
            senderId: _myStudentNumber ?? '',
            content: content,
            isRead: false,
            createdAt: DateTime.now(),
            isMine: true,
          );
          
          if (mounted) {
            setState(() {
              _messages.add(tempMessage);
            });
            
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (_scrollController.hasClients) {
                _scrollController.animateTo(
                  _scrollController.position.maxScrollExtent,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                );
              }
            });
          }
          
          _messageController.clear();
        }
      } else {
        throw Exception('채팅방 생성 실패: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ [채팅방 생성] 실패: $e');
      setState(() => _isCreatingRoom = false);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('채팅방 생성에 실패했습니다: $e')),
        );
      }
    }
  }

  // 채팅방 나가기
  Future<void> _leaveRoom() async {
    // 🆕 임시 채팅방이면 그냥 나가기
    if (_currentRoomId == null) {
      print('🚪 [채팅방 나가기] 임시 채팅방 - 서버에 생성되지 않았으므로 그냥 나가기');
      if (mounted) {
        Navigator.pop(context, false);
      }
      return;
    }
    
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
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      final response = await http.delete(
        Uri.parse('$_baseUrl/chat/rooms/$_currentRoomId/leave'),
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
    return PopScope(
      canPop: true,
      onPopInvoked: (didPop) {
        if (didPop) {
          // 뒤로가기 시 채팅방 목록을 새로고침하도록 신호 전송
          // Navigator.pop은 이미 실행된 상태이므로 여기서는 아무것도 하지 않음
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true, // 키보드가 올라올 때 화면 크기 조정
        appBar: AppBar(
          title: Text(widget.roomTitle),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              Navigator.pop(context, true); // true 반환하여 새로고침 신호
            },
          ),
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
    ),
    ); // PopScope 닫기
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
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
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
      ),
    );
  }
}
