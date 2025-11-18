import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'models/board_models.dart';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'utils/storage.dart'; // 통합 스토리지
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'utils/cookie_manager.dart';
import 'post_create_page.dart';
import 'search_page.dart';
import 'chat_room_page.dart';

class PostDetailPage extends StatefulWidget {
  final int postId;

  const PostDetailPage({
    super.key,
    required this.postId,
  });

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> with WidgetsBindingObserver {
  final _commentController = TextEditingController();
  final _cookieManager = CookieManager();
  
  Post? _post;
  List<Comment> _comments = [];
  bool _isLoading = true;
  Comment? _replyingTo; // 답글 달 댓글
  bool _isFirstLoad = true; // 최초 로드 여부
  Comment? _editingComment; // 수정 중인 댓글

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this); // 앱 생명주기 감지
    _loadPostDetail();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _commentController.dispose();
    super.dispose();
  }

  // 앱 생명주기 변화 감지
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    
    if (state == AppLifecycleState.resumed) {
      // 포그라운드로 돌아오면 게시글 새로고침
      print('🟢 [생명주기] 포그라운드 복귀 - 게시글 새로고침');
      _loadPostDetail();
    }
  }

  // 시간 차이 계산 함수
  String _formatTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    // 1분 이내만 "방금 전"
    if (difference.inSeconds < 60) {
      return '방금 전';
    }
    
    // 그 외는 실제 날짜/시간 표시
    final year = dateTime.year;
    final month = dateTime.month;
    final day = dateTime.day;
    final hour = dateTime.hour;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    
    // 오늘이면 시간만 표시
    if (now.year == year && now.month == month && now.day == day) {
      final isPM = hour >= 12;
      final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
      return '오${isPM ? "후" : "전"} $displayHour:$minute';
    }
    
    // 올해면 월/일 시간 표시
    if (now.year == year) {
      final isPM = hour >= 12;
      final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
      return '$month/$day 오${isPM ? "후" : "전"} $displayHour:$minute';
    }
    
    // 작년 이전이면 년/월/일 표시
    return '$year/$month/$day';
  }

  // 게시글 상세 정보 로드
  Future<void> _loadPostDetail({bool forceReload = false}) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) {
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/login');
        }
        return;
      }

      // 최초 로드일 때 또는 강제 새로고침일 때 게시글 정보 불러오기
      if (_isFirstLoad || forceReload) {
        final serverUrl = 'http://lcsvictory.cloud:5250/posts/${widget.postId}';
        
        // 항상 쿠키 포함 (조회수 증가 방지)
        final headers = await _cookieManager.getHeadersWithCookies({
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        });
        
        final response = await http.get(
          Uri.parse(serverUrl),
          headers: headers,
        ).timeout(const Duration(seconds: 10));

        // 응답에서 쿠키 저장 (최초 로드일 때만)
        if (_isFirstLoad) {
          await _cookieManager.saveCookiesFromResponse(response);
        }

        if (response.statusCode == 200) {
          final json = jsonDecode(utf8.decode(response.bodyBytes));
          final post = Post.fromJson(json);
          
          if (mounted) {
            setState(() {
              _post = post;
              _isFirstLoad = false; // 최초 로드 완료
            });
          }
        }
      }

      // 댓글 로드 (매번 수행)
      await _loadComments(accessToken);
    } catch (e) {
      print('게시글 로드 에러: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // 댓글 로드
  Future<void> _loadComments(String accessToken) async {
    try {
      final serverUrl = 'http://lcsvictory.cloud:5250/posts/${widget.postId}/comments';
      final response = await http.get(
        Uri.parse(serverUrl),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> commentsJson = jsonDecode(utf8.decode(response.bodyBytes));
        final comments = commentsJson.map((json) => Comment.fromJson(json)).toList();
        
        if (mounted) {
          setState(() {
            _comments = comments;
          });
        }
      }
    } catch (e) {
      print('댓글 로드 에러: $e');
    }
  }

  // 좋아요 토글
  Future<void> _toggleLike() async {
    if (_post == null) return;

    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      final serverUrl = 'http://lcsvictory.cloud:5250/posts/${widget.postId}/like';
      final response = await http.post(
        Uri.parse(serverUrl),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        // 좋아요 상태만 토글 (조회수 증가 방지)
        setState(() {
          _post = Post(
            id: _post!.id,
            category: _post!.category,
            title: _post!.title,
            content: _post!.content,
            authorId: _post!.authorId,
            authorName: _post!.authorName,
            authorDepartment: _post!.authorDepartment,
            createdAt: _post!.createdAt,
            updatedAt: _post!.updatedAt,
            viewCount: _post!.viewCount,
            likeCount: _post!.isLikedByMe ? _post!.likeCount - 1 : _post!.likeCount + 1,
            commentCount: _post!.commentCount,
            imageUrls: _post!.imageUrls,
            hashtags: _post!.hashtags,
            isLikedByMe: !_post!.isLikedByMe,
            isMine: _post!.isMine,
          );
        });
      }
    } catch (e) {
      print('좋아요 토글 에러: $e');
    }
  }

  // 댓글 작성
  Future<void> _submitComment() async {
    final content = _commentController.text.trim();
    if (content.isEmpty) return;

    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      final serverUrl = 'http://lcsvictory.cloud:5250/posts/${widget.postId}/comments';
      final response = await http.post(
        Uri.parse(serverUrl),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'content': content,
          'parent_comment_id': _replyingTo?.id,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 || response.statusCode == 201) {
        _commentController.clear();
        setState(() {
          _replyingTo = null;
        });
        _loadPostDetail(); // 새로고침
      }
    } catch (e) {
      print('댓글 작성 에러: $e');
    }
  }

  // 댓글 수정
  Future<void> _updateComment() async {
    final content = _commentController.text.trim();
    if (content.isEmpty || _editingComment == null) return;

    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      final serverUrl = 'http://lcsvictory.cloud:5250/comments/${_editingComment!.id}';
      final response = await http.put(
        Uri.parse(serverUrl),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'content': content,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        _commentController.clear();
        setState(() {
          _editingComment = null;
        });
        _loadPostDetail(); // 새로고침
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('댓글이 수정되었습니다')),
          );
        }
      }
    } catch (e) {
      print('댓글 수정 에러: $e');
    }
  }

  // 댓글 좋아요 토글
  Future<void> _toggleCommentLike(int commentId) async {
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      final serverUrl = 'http://lcsvictory.cloud:5250/comments/$commentId/like';
      final response = await http.post(
        Uri.parse(serverUrl),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        // 댓글 목록만 다시 불러오기
        final token = await secureStorage.read(key: accessTokenKey);
        if (token != null) {
          await _loadComments(token);
        }
      }
    } catch (e) {
      print('댓글 좋아요 토글 에러: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true, // 키보드가 올라올 때 화면 크기 조정
      appBar: AppBar(
        title: Text(_post?.category.displayName ?? '게시글'),
        actions: [
          // 쪽지 아이콘 (내 글이 아닐 때만)
          if (_post?.isMine == false)
            IconButton(
              icon: const Icon(Icons.mail_outline),
              onPressed: () => _sendMessage(_post!.authorId, _post!.id, null),
              tooltip: '쪽지 보내기',
            ),
          if (_post?.isMine == true)
            PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'edit') {
                  // 게시글 수정 페이지로 이동
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PostCreatePage(
                        category: _post!.category,
                        post: _post,
                      ),
                    ),
                  );
                  
                  // 수정 후 돌아오면 새로고침
                  if (result == true) {
                    _loadPostDetail(forceReload: true);
                  }
                } else if (value == 'delete') {
                  _deletePost();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: Text('수정'),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('삭제'),
                ),
              ],
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _post == null
              ? const Center(child: Text('게시글을 불러올 수 없습니다'))
              : Column(
                  children: [
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: () async {
                          await _loadPostDetail(forceReload: true);
                        },
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(
                            left: 18,
                            right: 18,
                            top: 18,
                            bottom: 18,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 작성자 정보
                              _buildAuthorInfo(),
                              const SizedBox(height: 16),

                              // 제목
                              Text(
                                _post!.title,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 12),

                            // 본문 (해시태그 포함)
                            _buildContent(),
                            const SizedBox(height: 16),

                            // 이미지
                            if (_post!.imageUrls.isNotEmpty) ...[
                              _buildImages(),
                              const SizedBox(height: 16),
                            ],

                            // 좋아요/조회수
                            _buildStats(),
                            const SizedBox(height: 24),

                            const Divider(),
                            const SizedBox(height: 16),

                            // 댓글
                            _buildComments(),
                          ],
                        ),
                      ),
                      ),
                    ),

                    // 댓글 입력
                    _buildCommentInput(),
                  ],
                ),
    );
  }

  // 작성자 정보
  Widget _buildAuthorInfo() {
    return Row(
      children: [
        const CircleAvatar(
          radius: 20,
          child: Icon(Icons.person),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _post!.getAuthorDisplay(),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '${_post!.createdAt.month}/${_post!.createdAt.day} '
              '오${_post!.createdAt.hour >= 12 ? "후" : "전"} '
              '${_post!.createdAt.hour > 12 ? _post!.createdAt.hour - 12 : _post!.createdAt.hour}시 '
              '${_post!.createdAt.minute}분',
              style: const TextStyle(
                fontSize: 13,
                color: Colors.black54,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // 본문 (해시태그 파란색 처리)
  Widget _buildContent() {
    final content = _post!.content;
    final spans = <TextSpan>[];
    final regex = RegExp(r'(#[^\s#]+)|([^#]+)');
    final matches = regex.allMatches(content);

    for (final match in matches) {
      final text = match.group(0)!;
      if (text.startsWith('#')) {
        // 해시태그 - 클릭 가능
        spans.add(
          TextSpan(
            text: text,
            style: const TextStyle(
              color: Colors.blue,
              fontWeight: FontWeight.w600,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () {
                // 해시태그 클릭 시 검색 페이지로 이동
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SearchPage(initialQuery: text),
                  ),
                );
              },
          ),
        );
      } else {
        // 일반 텍스트
        spans.add(TextSpan(text: text));
      }
    }

    return RichText(
      text: TextSpan(
        style: const TextStyle(
          fontSize: 16,
          color: Colors.black87,
          height: 1.5,
        ),
        children: spans,
      ),
    );
  }

  // 이미지
  Widget _buildImages() {
    return Column(
      children: _post!.imageUrls.asMap().entries.map((entry) {
        final index = entry.key;
        final url = entry.value;
        
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      height: 200,
                      color: Colors.grey.shade200,
                      child: const Center(
                        child: Icon(Icons.broken_image, size: 48),
                      ),
                    );
                  },
                ),
              ),
              // 다운로드 버튼
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: IconButton(
                    icon: const Icon(
                      Icons.download,
                      color: Colors.white,
                      size: 20,
                    ),
                    onPressed: () => _downloadImage(url, index),
                    tooltip: '이미지 다운로드',
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // 통계
  Widget _buildStats() {
    return Row(
      children: [
        IconButton(
          icon: Icon(
            _post!.isLikedByMe ? Icons.thumb_up : Icons.thumb_up_outlined,
            color: _post!.isLikedByMe ? Colors.blue : Colors.black54,
          ),
          onPressed: _toggleLike,
        ),
        Text('${_post!.likeCount}'),
        const SizedBox(width: 16),
        const Icon(Icons.visibility_outlined, size: 20, color: Colors.black54),
        const SizedBox(width: 4),
        Text('${_post!.viewCount}'),
        const SizedBox(width: 16),
        const Icon(Icons.chat_bubble_outline, size: 20, color: Colors.black54),
        const SizedBox(width: 4),
        Text('${_post!.commentCount}'),
      ],
    );
  }

  // 댓글 목록
  Widget _buildComments() {
    if (_comments.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Text(
            '첫 번째 댓글을 남겨보세요!',
            style: TextStyle(color: Colors.black54),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: _comments.map((comment) => _buildCommentItem(comment)).toList(),
    );
  }

  // 댓글 아이템
  Widget _buildCommentItem(Comment comment, {bool isReply = false}) {
    return Padding(
      padding: EdgeInsets.only(
        left: isReply ? 40 : 0,
        bottom: 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 16,
                child: Icon(Icons.person, size: isReply ? 16 : 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          comment.getAuthorDisplay(),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        // 수정됨 표시 (createdAt과 updatedAt이 다르면)
                        if (comment.updatedAt != null && 
                            comment.updatedAt!.isAfter(comment.createdAt))
                          const Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Text(
                              '(수정됨)',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.black45,
                              ),
                            ),
                          ),
                        const SizedBox(width: 8),
                        Text(
                          _formatTimeAgo(comment.createdAt),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                        ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      comment.getDisplayContent(),
                      style: TextStyle(
                        fontSize: 14,
                        color: comment.isDeleted ? Colors.black54 : Colors.black87,
                      ),
                    ),
                    if (!comment.isDeleted) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _replyingTo = comment;
                                _editingComment = null; // 답글 모드로 전환
                              });
                            },
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 0),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text('답글', style: TextStyle(fontSize: 12)),
                          ),
                          if (comment.isMine) ...[
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _editingComment = comment;
                                  _replyingTo = null; // 수정 모드로 전환
                                  _commentController.text = comment.content;
                                });
                              },
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 0),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text('수정', style: TextStyle(fontSize: 12)),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: () => _deleteComment(comment.id),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 0),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text('삭제', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              // 쪽지 아이콘과 추천 버튼을 한 줄로 표시
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 쪽지 아이콘 (내 댓글이 아닐 때만)
                  if (!comment.isMine && !comment.isDeleted)
                    GestureDetector(
                      onTap: () => _sendMessage(
                        comment.authorId,
                        _post!.id,
                        comment.id,
                      ),
                      child: const Padding(
                        padding: EdgeInsets.only(right: 12),
                        child: Icon(
                          Icons.mail_outline,
                          size: 18,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                  // 좋아요 버튼
                  GestureDetector(
                    onTap: () => _toggleCommentLike(comment.id),
                    child: Icon(
                      comment.isLikedByMe ? Icons.thumb_up : Icons.thumb_up_outlined,
                      size: 18,
                      color: comment.isLikedByMe ? Colors.blue : Colors.black54,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${comment.likeCount}',
                    style: TextStyle(
                      fontSize: 11,
                      color: comment.isLikedByMe ? Colors.blue : Colors.black54,
                    ),
                  ),
                ],
              ),
            ],
          ),
          
          // 대댓글
          if (comment.replies.isNotEmpty)
            ...comment.replies.map((reply) => _buildCommentItem(reply, isReply: true)),
        ],
      ),
    );
  }

  // 댓글 입력
  Widget _buildCommentInput() {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 4,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 답글 작성 중 표시
            if (_replyingTo != null)
            Container(
              padding: const EdgeInsets.all(8),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_replyingTo!.authorName}님에게 답글 작성 중',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      setState(() {
                        _replyingTo = null;
                        _commentController.clear();
                      });
                    },
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
          // 댓글 수정 중 표시
          if (_editingComment != null)
            Container(
              padding: const EdgeInsets.all(8),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '댓글 수정 중',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      setState(() {
                        _editingComment = null;
                        _commentController.clear();
                      });
                    },
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _commentController,
                  decoration: InputDecoration(
                    hintText: _editingComment != null ? '댓글 수정하기' : '댓글 입력하기',
                    filled: true,
                    fillColor: const Color(0xFFF3F4F6),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                  maxLines: null,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: Icon(_editingComment != null ? Icons.check : Icons.send),
                onPressed: _editingComment != null ? _updateComment : _submitComment,
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  // 쪽지 보내기 (기존 채팅방 확인 후 이동)
  Future<void> _sendMessage(String partnerId, int postId, int? commentId) async {
    print('🔍 [쪽지 보내기] 기존 채팅방 확인 중');
    print('  - partner_id: $partnerId');
    print('  - post_id: $postId');
    print('  - comment_id: $commentId');

    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) {
        print('❌ 토큰 없음 - 로그인 필요');
        return;
      }

      // 1. GET /chat/rooms 호출하여 채팅방 목록 조회
      final serverUrl = 'http://lcsvictory.cloud:5250/chat/rooms';
      final response = await http.get(
        Uri.parse(serverUrl),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final json = jsonDecode(utf8.decode(response.bodyBytes));
        final rooms = json['rooms'] as List<dynamic>;

        // 2. 같은 partnerId, postId, commentId를 모두 가진 채팅방 찾기
        print('🔍 채팅방 검색 중...');
        print('  - 찾는 조건: partner_id=$partnerId, post_id=$postId, comment_id=$commentId');
        print('  - 전체 채팅방 수: ${rooms.length}');
        
        final existingRoom = rooms.cast<Map<String, dynamic>?>().firstWhere(
          (room) {
            if (room == null) return false;
            
            final matchPartnerId = room['partner_id'] == partnerId;
            final matchPostId = room['post_id'] == postId;
            // commentId는 null일 수 있으므로 둘 다 null이거나 값이 같아야 함
            final matchCommentId = (room['comment_id'] == null && commentId == null) ||
                                   (room['comment_id'] == commentId);
            
            print('  - 방 ${room['id']}: partner_id=${room['partner_id']}, post_id=${room['post_id']}, comment_id=${room['comment_id']}');
            print('    매칭: partner=$matchPartnerId, post=$matchPostId, comment=$matchCommentId');
            
            return matchPartnerId && matchPostId && matchCommentId;
          },
          orElse: () => null,
        );

        if (existingRoom != null) {
          // 기존 채팅방이 있으면 해당 채팅방으로 이동
          print('✅ 기존 채팅방 발견 - roomId: ${existingRoom['id']}');
          if (mounted) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatRoomPage(
                  roomId: existingRoom['id'],
                  roomTitle: existingRoom['title'],
                  partnerId: partnerId,
                  postId: postId,
                  commentId: commentId,
                ),
              ),
            );
          }
        } else {
          // 기존 채팅방이 없으면 임시 채팅방으로 이동
          print('📝 일치하는 채팅방 없음 - 임시 채팅방 생성');
          if (mounted) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatRoomPage(
                  roomId: null,  // null = 임시 채팅방
                  roomTitle: _post!.title,  // 게시글 제목 사용
                  partnerId: partnerId,
                  postId: postId,
                  commentId: commentId,
                ),
              ),
            );
          }
        }
      } else {
        print('⚠️ API 에러: ${response.statusCode}');
        // 에러 시 임시 채팅방으로 fallback
        if (mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChatRoomPage(
                roomId: null,
                roomTitle: _post!.title,
                partnerId: partnerId,
                postId: postId,
                commentId: commentId,
              ),
            ),
          );
        }
      }
    } catch (e) {
      print('❌ 채팅방 확인 에러: $e');
      // 에러 시 임시 채팅방으로 fallback
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatRoomPage(
              roomId: null,
              roomTitle: _post!.title,
              partnerId: partnerId,
              postId: postId,
              commentId: commentId,
            ),
          ),
        );
      }
    }
  }

  // 게시글 삭제
  Future<void> _deletePost() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('게시글 삭제'),
        content: const Text('정말 삭제하시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      final serverUrl = 'http://lcsvictory.cloud:5250/posts/${widget.postId}';
      final response = await http.delete(
        Uri.parse(serverUrl),
        headers: {
          'Authorization': 'Bearer $accessToken',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        if (mounted) {
          Navigator.pop(context, true); // 삭제 성공
        }
      }
    } catch (e) {
      print('게시글 삭제 에러: $e');
    }
  }

  // 댓글 삭제
  Future<void> _deleteComment(int commentId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('댓글 삭제'),
        content: const Text('정말 삭제하시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      final serverUrl = 'http://lcsvictory.cloud:5250/comments/$commentId';
      final response = await http.delete(
        Uri.parse(serverUrl),
        headers: {
          'Authorization': 'Bearer $accessToken',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        _loadPostDetail(); // 새로고침

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('댓글이 삭제되었습니다')),
          );
        }
      }
    } catch (e) {
      print('댓글 삭제 에러: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('삭제 실패: $e')),
        );
      }
    }
  }

  // 이미지 다운로드
  Future<void> _downloadImage(String url, int index) async {
    try {
      // 다운로드 시작 알림
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('이미지 다운로드 중...')),
        );
      }

      // 저장 경로 설정
      Directory? directory;
      String fileName;
      
      if (Platform.isAndroid) {
        // Android: Downloads 폴더
        directory = Directory('/storage/emulated/0/Download');
        if (!await directory.exists()) {
          directory = await getExternalStorageDirectory();
        }
      } else if (Platform.isIOS) {
        // iOS: Documents 폴더
        directory = await getApplicationDocumentsDirectory();
      }

      if (directory == null) {
        throw Exception('저장 경로를 찾을 수 없습니다');
      }

      // 파일명 생성
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      fileName = 'post_${widget.postId}_image_${index + 1}_$timestamp.jpg';
      final filePath = '${directory.path}/$fileName';

      // Dio를 사용한 다운로드
      final dio = Dio();
      await dio.download(
        url,
        filePath,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            print('다운로드 진행: ${(received / total * 100).toStringAsFixed(0)}%');
          }
        },
      );

      // 다운로드 완료 알림
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('이미지가 저장되었습니다\n위치: ${directory.path}/$fileName'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      print('이미지 다운로드 에러: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('다운로드 실패: $e')),
        );
      }
    }
  }
}
