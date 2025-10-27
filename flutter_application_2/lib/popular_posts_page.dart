import 'package:flutter/material.dart';
import 'models/board_models.dart';
import 'post_detail_page.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class PopularPostsPage extends StatefulWidget {
  const PopularPostsPage({super.key});

  @override
  State<PopularPostsPage> createState() => _PopularPostsPageState();
}

class _PopularPostsPageState extends State<PopularPostsPage> {
  final _storage = const FlutterSecureStorage();
  final _scrollController = ScrollController();
  
  List<Post> _posts = [];
  bool _isLoading = false;
  bool _hasMore = true;
  int _currentPage = 1;
  final int _pageSize = 20;

  @override
  void initState() {
    super.initState();
    _loadPosts();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // 무한 스크롤
  void _onScroll() {
    if (_scrollController.position.pixels >= 
        _scrollController.position.maxScrollExtent - 200) {
      if (!_isLoading && _hasMore) {
        _loadMorePosts();
      }
    }
  }

  // 인기글 로드
  Future<void> _loadPosts({bool refresh = false}) async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      if (refresh) {
        _currentPage = 1;
        _posts.clear();
        _hasMore = true;
      }
    });

    try {
      final accessToken = await _storage.read(key: 'access_token');
      if (accessToken == null) {
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/login');
        }
        return;
      }

      final serverUrl = 'http://lcsvictory.cloud:5250/boards/popular'
          '?page=$_currentPage&limit=$_pageSize';
      
      final response = await http.get(
        Uri.parse(serverUrl),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> postsJson = jsonDecode(utf8.decode(response.bodyBytes));
        final newPosts = postsJson.map((json) => Post.fromJson(json)).toList();
        
        if (mounted) {
          setState(() {
            if (refresh) {
              _posts = newPosts;
            } else {
              _posts.addAll(newPosts);
            }
            _hasMore = newPosts.length >= _pageSize;
          });
        }
      }
    } catch (e) {
      print('인기글 로드 에러: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // 더 많은 게시글 로드
  Future<void> _loadMorePosts() async {
    _currentPage++;
    await _loadPosts();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('인기글'),
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadPosts(refresh: true),
        child: _posts.isEmpty && !_isLoading
            ? _buildEmptyState()
            : ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(18),
                itemCount: _posts.length + (_hasMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == _posts.length) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildPostCard(_posts[index]),
                  );
                },
              ),
      ),
    );
  }

  // 게시글 카드
  Widget _buildPostCard(Post post) {
    return InkWell(
      onTap: () async {
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PostDetailPage(postId: post.id),
          ),
        );
        
        // 게시글 수정/삭제 후 돌아오면 새로고침
        if (result == true) {
          _loadPosts(refresh: true);
        }
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 카테고리 태그 (좌측 상단)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.blue.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                post.category.displayName,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.blue.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 8),
            
            // 제목
            Text(
              post.title,
              style: const TextStyle(
                fontSize: 14, // 16 -> 14
                fontWeight: FontWeight.w600,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            
            // 날짜 및 통계
            Row(
              children: [
                Text(
                  '${post.createdAt.month}/${post.createdAt.day}',
                  style: const TextStyle(
                    fontSize: 11, // 13 -> 11
                    color: Colors.black54,
                  ),
                ),
                const Spacer(),
                const Icon(Icons.thumb_up_outlined, size: 14, color: Colors.black54), // 16 -> 14
                const SizedBox(width: 4),
                Text(
                  '${post.likeCount}',
                  style: const TextStyle(fontSize: 11, color: Colors.black54), // 13 -> 11
                ),
                const SizedBox(width: 12),
                const Icon(Icons.chat_bubble_outline, size: 14, color: Colors.black54), // 16 -> 14
                const SizedBox(width: 4),
                Text(
                  '${post.commentCount}',
                  style: const TextStyle(fontSize: 11, color: Colors.black54), // 13 -> 11
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // 빈 상태
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.article_outlined,
            size: 64,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          const Text(
            '인기글이 없습니다',
            style: TextStyle(
              fontSize: 16,
              color: Colors.black54,
            ),
          ),
        ],
      ),
    );
  }
}
