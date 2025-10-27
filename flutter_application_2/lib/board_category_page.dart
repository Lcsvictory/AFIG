import 'package:flutter/material.dart';
import 'models/board_models.dart';
import 'post_detail_page.dart';
import 'post_create_page.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'my_info_page.dart';
import 'search_page.dart';

class BoardCategoryPage extends StatefulWidget {
  final BoardCategory category;

  const BoardCategoryPage({
    super.key,
    required this.category,
  });

  @override
  State<BoardCategoryPage> createState() => _BoardCategoryPageState();
}

class _BoardCategoryPageState extends State<BoardCategoryPage> {
  final _storage = const FlutterSecureStorage();
  final _scrollController = ScrollController();
  
  List<Post> _posts = [];
  SortOption _sortOption = SortOption.latest;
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

  // 게시글 로드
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

      final serverUrl = 'http://lcsvictory.cloud:5250/boards/${widget.category.value}/posts'
          '?sort=${_sortOption.value}&page=$_currentPage&limit=$_pageSize';
      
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
      print('게시글 로드 에러: $e');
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

  // 정렬 옵션 변경
  void _changeSortOption(SortOption? option) {
    if (option != null && option != _sortOption) {
      setState(() {
        _sortOption = option;
      });
      _loadPosts(refresh: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.category.displayName),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SearchPage()),
            );
          },
          ),
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MyInfoPage()),
            );
          },
          ),
        ],
      ),
      body: Column(
        children: [
          // 정렬 및 글 작성 버튼
          _buildFilterBar(),
          
          // 게시글 리스트
          Expanded(
            child: RefreshIndicator(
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
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          // 글 작성 페이지로 이동
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PostCreatePage(category: widget.category),
            ),
          );
          
          // 글 작성 후 돌아오면 새로고침
          if (result == true) {
            _loadPosts(refresh: true);
          }
        },
        child: const Icon(Icons.edit),
      ),
    );
  }

  // 필터 바 (정렬 + 글 작성)
  Widget _buildFilterBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // 글 작성 버튼
          ElevatedButton(
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PostCreatePage(category: widget.category),
                ),
              );
              
              if (result == true) {
                _loadPosts(refresh: true);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE0E0E0),
              foregroundColor: Colors.black87,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            child: const Text('글 작성'),
          ),
          const Spacer(),
          
          // 정렬 드롭다운
          DropdownButton<SortOption>(
            value: _sortOption,
            underline: const SizedBox(),
            items: SortOption.values.map((option) {
              return DropdownMenuItem(
                value: option,
                child: Text(option.displayName),
              );
            }).toList(),
            onChanged: _changeSortOption,
          ),
        ],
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
            Text(
              post.title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  '${post.createdAt.month}/${post.createdAt.day}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.black54,
                  ),
                ),
                const Spacer(),
                const Icon(Icons.thumb_up_outlined, size: 16, color: Colors.black54),
                const SizedBox(width: 4),
                Text(
                  '${post.likeCount}',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(width: 12),
                const Icon(Icons.chat_bubble_outline, size: 16, color: Colors.black54),
                const SizedBox(width: 4),
                Text(
                  '${post.commentCount}',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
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
          const Icon(
            Icons.article_outlined,
            size: 64,
            color: Colors.black26,
          ),
          const SizedBox(height: 16),
          const Text(
            '아직 게시글이 없습니다',
            style: TextStyle(
              fontSize: 16,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PostCreatePage(category: widget.category),
                ),
              );
              
              if (result == true) {
                _loadPosts(refresh: true);
              }
            },
            child: const Text('첫 번째 글 작성하기'),
          ),
        ],
      ),
    );
  }
}
