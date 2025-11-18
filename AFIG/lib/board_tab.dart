import 'package:flutter/material.dart';
import 'models/board_models.dart';
import 'board_category_page.dart';
// import 'search_page.dart';
// import 'my_info_page.dart';
import 'post_detail_page.dart';
import 'popular_posts_page.dart';
import 'my_posts_page.dart'; // 내가 쓴 글 페이지
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'utils/storage.dart'; // 통합 스토리지

class BoardTab extends StatefulWidget {
  const BoardTab({super.key});

  @override
  State<BoardTab> createState() => _BoardTabState();
}

class _BoardTabState extends State<BoardTab> {
  List<Post> _popularPosts = [];
  Map<BoardCategory, Post?> _latestPosts = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadBoardData();
  }

  // 게시판 데이터 로드
  Future<void> _loadBoardData() async {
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

      // 인기글 로드
      await _loadPopularPosts(accessToken);

      // 각 카테고리별 최신글 로드
      for (var category in BoardCategory.values) {
        await _loadLatestPost(category, accessToken);
      }
    } catch (e) {
      print('게시판 데이터 로드 에러: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // 인기글 로드 (최근 7일간 좋아요+댓글 많은 순)
  Future<void> _loadPopularPosts(String accessToken) async {
    try {
      const serverUrl = 'http://lcsvictory.cloud:5250/boards/popular?limit=5';
      final response = await http.get(
        Uri.parse(serverUrl),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> postsJson = jsonDecode(utf8.decode(response.bodyBytes));
        final posts = postsJson.map((json) => Post.fromJson(json)).toList();
        
        if (mounted) {
          setState(() {
            _popularPosts = posts;
          });
        }
      }
    } catch (e) {
      print('인기글 로드 에러: $e');
    }
  }

  // 카테고리별 최신글 1개 로드
  Future<void> _loadLatestPost(BoardCategory category, String accessToken) async {
    try {
      final serverUrl = 'http://lcsvictory.cloud:5250/boards/${category.value}/posts?sort=latest&limit=1';
      final response = await http.get(
        Uri.parse(serverUrl),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> postsJson = jsonDecode(utf8.decode(response.bodyBytes));
        if (postsJson.isNotEmpty) {
          final post = Post.fromJson(postsJson[0]);
          
          if (mounted) {
            setState(() {
              _latestPosts[category] = post;
            });
          }
        }
      }
    } catch (e) {
      print('${category.displayName} 최신글 로드 에러: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadBoardData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // // 헤더
              // _buildHeader(),
              // const SizedBox(height: 18),

              // 인기글 섹션
              _buildPopularSection(),
              const SizedBox(height: 24),

              // 종류별 게시판 섹션
              _buildCategoriesSection(),
              const SizedBox(height: 16),

              // 내가 쓴 글 보기 버튼
              _buildMyPostsButton(),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // 헤더
  // Widget _buildHeader() {
  //   return Row(
  //     children: [
  //       // const Text(
  //       //   '게시판',
  //       //   style: TextStyle(
  //       //     fontSize: 28,
  //       //     fontWeight: FontWeight.w700,
  //       //   ),
  //       // ),
  //       // const Spacer(),
  //       // IconButton(
  //       //   icon: const Icon(Icons.search, size: 28),
  //       //   onPressed: () {
  //       //     Navigator.push(
  //       //       context,
  //       //       MaterialPageRoute(builder: (_) => const SearchPage()),
  //       //     );
  //       //   },
  //       // ),
  //       // IconButton(
  //       //   icon: const Icon(Icons.person, size: 28),
  //       //   onPressed: () {
  //       //     Navigator.push(
  //       //       context,
  //       //       MaterialPageRoute(builder: (_) => const MyInfoPage()),
  //       //     );
  //       //   },
  //       // ),
  //     ],
  //   );
  // }

  // 인기글 섹션
  Widget _buildPopularSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              '인기글',
              style: TextStyle(
                fontSize: 16, // 18 -> 16
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () {
                // 인기글 전체 보기
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PopularPostsPage()),
                );
              },
              child: const Text('더보기 +'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _isLoading
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ),
              )
            : _popularPosts.isEmpty
                ? _buildEmptyState('인기글이 없습니다')
                : Column(
                    children: _popularPosts
                        .map((post) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _buildPostCard(post),
                            ))
                        .toList(),
                  ),
      ],
    );
  }

  // 종류별 게시판 섹션
  Widget _buildCategoriesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '종류별 게시판',
          style: TextStyle(
            fontSize: 16, // 18 -> 16
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            children: BoardCategory.values.map((category) {
              final latestPost = _latestPosts[category];
              return _buildCategoryItem(
                category,
                latestPost?.title ?? '게시물이 없습니다.',
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // 카테고리 아이템
  Widget _buildCategoryItem(BoardCategory category, String latestTitle) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BoardCategoryPage(category: category),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Text(
              category.displayName,
              style: const TextStyle(
                fontSize: 14, // 16 -> 14
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                latestTitle,
                style: const TextStyle(
                  fontSize: 13, // 15 -> 13
                  color: Colors.black87,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.black54),
          ],
        ),
      ),
    );
  }

  // 내가 쓴 글 보기 버튼
  Widget _buildMyPostsButton() {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const MyPostsPage()),
        );
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.all(14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.edit_note, size: 20, color: Colors.black87),
            const SizedBox(width: 8),
            const Text(
              '내가 쓴 글 보기',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const Spacer(),
            const Icon(Icons.chevron_right, color: Colors.black54),
          ],
        ),
      ),
    );
  }

  // 게시글 카드
  Widget _buildPostCard(Post post) {
    return InkWell(
      onTap: () async {
        // 게시글 상세 페이지로 이동
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PostDetailPage(postId: post.id),
          ),
        );
        
        // 게시글 수정/삭제 후 돌아오면 새로고침
        if (result == true) {
          _loadBoardData();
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
                fontSize: 14, // 16 -> 14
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
                    fontSize: 11, // 13 -> 11
                    color: Colors.black54,
                  ),
                ),
                const Spacer(),
                const Icon(Icons.visibility_outlined, size: 14, color: Colors.black54), // 조회수 아이콘
                const SizedBox(width: 4),
                Text(
                  '${post.viewCount}',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
                const SizedBox(width: 12),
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
  Widget _buildEmptyState(String message) {
    return Container(
      padding: const EdgeInsets.all(40),
      child: Center(
        child: Text(
          message,
          style: const TextStyle(
            fontSize: 13, // 15 -> 13
            color: Colors.black54,
          ),
        ),
      ),
    );
  }
}
