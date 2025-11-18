import 'package:flutter/material.dart';
import 'models/board_models.dart';
import 'post_detail_page.dart';
import 'post_create_page.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'utils/storage.dart'; // 통합 스토리지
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
  final _scrollController = ScrollController();
  
  List<Post> _posts = [];
  SortOption _sortOption = SortOption.latest;
  bool _isLoading = false;
  bool _hasMore = true;
  int? _lastCursor; // 마지막 게시글 ID (커서)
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
        _lastCursor = null;
        _posts.clear();
        _hasMore = true;
      }
    });

    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) {
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/login');
        }
        return;
      }

      // 커서 기반 페이지네이션 (cursor = 마지막 게시글 ID)
      String serverUrl = 'http://lcsvictory.cloud:5250/boards/${widget.category.value}/posts'
          '?sort=${_sortOption.value}&limit=$_pageSize';

      if (_lastCursor != null) {
        serverUrl += '&cursor=$_lastCursor';
      }

      print('📡 [API 요청] $serverUrl');
      print('   정렬: ${_sortOption.displayName} (${_sortOption.value})');
      print('   커서: ${_lastCursor ?? "없음 (첫 페이지)"}');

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

        print('✅ [로드 완료] ${newPosts.length}개 게시글 로드 (정렬: ${_sortOption.displayName})');

        // 모든 게시글 정보 출력
        for (int i = 0; i < newPosts.length; i++) {
          final post = newPosts[i];
          print('   ${i + 1}번째: "${post.title}"');
          print('      조회: ${post.viewCount}, 좋아요: ${post.likeCount}, 댓글: ${post.commentCount}');
        }

        // 정렬 기준별 검증
        if (_sortOption == SortOption.views && newPosts.length > 1) {
          bool isSorted = true;
          for (int i = 0; i < newPosts.length - 1; i++) {
            if (newPosts[i].viewCount < newPosts[i + 1].viewCount) {
              isSorted = false;
              print('⚠️ [정렬 오류] 조회순 정렬이 잘못됨: ${newPosts[i].viewCount} < ${newPosts[i + 1].viewCount}');
              break;
            }
          }
          if (isSorted) {
            print('✅ [정렬 확인] 조회순 정렬 정상');
          }
        }

        if (mounted) {
          setState(() {
            if (refresh) {
              _posts = newPosts;
            } else {
              _posts.addAll(newPosts);
            }

            // 다음 페이지를 위한 커서 업데이트 (마지막 게시글 ID)
            if (newPosts.isNotEmpty) {
              _lastCursor = newPosts.last.id;
              print('📌 [커서 업데이트] 다음 커서: $_lastCursor');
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

  // 더 많은 게시글 로드 (무한 스크롤)
  Future<void> _loadMorePosts() async {
    await _loadPosts();
  }

  // 정렬 옵션 변경
  void _changeSortOption(SortOption? option) {
    if (option != null && option != _sortOption) {
      print('🔄 [정렬 변경] ${_sortOption.displayName} → ${option.displayName}');
      setState(() {
        _sortOption = option;
        _lastCursor = null; // 커서 초기화
        _posts.clear();
        _hasMore = true;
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
                      padding: EdgeInsets.only(
                        left: 18,
                        right: 18,
                        top: 18,
                        bottom: 18 + MediaQuery.of(context).padding.bottom,
                      ),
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

  // 필터 바 (정렬만)
  Widget _buildFilterBar() {
    return Padding(
      padding: const EdgeInsets.only(right: 18, top: 0, bottom: 0),
      child: Row(
        children: [
          const Spacer(),
          
          // 정렬 드롭다운 (글씨 크기 20% 축소)
          DropdownButton<SortOption>(
            value: _sortOption,
            underline: const SizedBox(),
            style: const TextStyle(
              fontSize: 13.6, // 기본 17에서 20% 감소
              color: Colors.black87,
            ),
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
                const Icon(Icons.visibility_outlined, size: 16, color: Colors.black54),
                const SizedBox(width: 4),
                Text(
                  '${post.viewCount}',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(width: 12),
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
