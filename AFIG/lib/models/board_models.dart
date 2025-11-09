// 게시판 관련 데이터 모델

// 게시판 카테고리
enum BoardCategory {
  free('자유게시판', 'free'),
  market('장터게시판', 'market'),
  info('정보게시판', 'info'),
  hobby('취미게시판', 'hobby');

  final String displayName;
  final String value;
  const BoardCategory(this.displayName, this.value);

  static BoardCategory fromValue(String value) {
    return BoardCategory.values.firstWhere(
      (category) => category.value == value,
      orElse: () => BoardCategory.free,
    );
  }
}

// 정렬 옵션
enum SortOption {
  latest('최신순', 'latest'),
  views('조회순', 'views'),
  comments('댓글순', 'comments'),
  likes('좋아요순', 'likes');

  final String displayName;
  final String value;
  const SortOption(this.displayName, this.value);
}

// 게시글 모델
class Post {
  final int id;
  final BoardCategory category;
  final String title;
  final String content;
  final String authorId;
  final String authorName; // "익명", 닉네임, 본명
  final String? authorDepartment; // 학과 (장터게시판에서 필수)
  final DateTime createdAt;
  final DateTime? updatedAt;
  final int viewCount;
  final int likeCount;
  final int commentCount;
  final List<String> imageUrls;
  final List<String> hashtags;
  final bool isLikedByMe;
  final bool isMine; // 내가 작성한 글인지

  Post({
    required this.id,
    required this.category,
    required this.title,
    required this.content,
    required this.authorId,
    required this.authorName,
    this.authorDepartment,
    required this.createdAt,
    this.updatedAt,
    required this.viewCount,
    required this.likeCount,
    required this.commentCount,
    required this.imageUrls,
    required this.hashtags,
    required this.isLikedByMe,
    required this.isMine,
  });

  factory Post.fromJson(Map<String, dynamic> json) {
    return Post(
      id: json['id'] ?? 0,
      category: BoardCategory.fromValue(json['category'] ?? 'free'),
      title: json['title'] ?? '',
      content: json['content'] ?? '',
      authorId: json['author_id'] ?? '',
      authorName: json['author_name'] ?? '익명',
      authorDepartment: json['author_department'],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'])
          : null,
      viewCount: json['view_count'] ?? 0,
      likeCount: json['like_count'] ?? 0,
      commentCount: json['comment_count'] ?? 0,
      imageUrls: json['image_urls'] != null
          ? List<String>.from(json['image_urls'])
          : [],
      hashtags: json['hashtags'] != null
          ? List<String>.from(json['hashtags'])
          : [],
      isLikedByMe: json['is_liked_by_me'] ?? false,
      isMine: json['is_mine'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'category': category.value,
      'title': title,
      'content': content,
      'author_id': authorId,
      'author_name': authorName,
      'author_department': authorDepartment,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
      'view_count': viewCount,
      'like_count': likeCount,
      'comment_count': commentCount,
      'image_urls': imageUrls,
      'hashtags': hashtags,
      'is_liked_by_me': isLikedByMe,
      'is_mine': isMine,
    };
  }

  // 해시태그 추출 (본문에서 #태그 찾기)
  static List<String> extractHashtags(String content) {
    final regex = RegExp(r'#([^\s#]+)');
    final matches = regex.allMatches(content);
    return matches.map((match) => match.group(1)!).toList();
  }

  // 작성자 표시 (장터게시판은 학과 포함)
  String getAuthorDisplay() {
    if (category == BoardCategory.market && authorDepartment != null) {
      return '$authorName ($authorDepartment)';
    }
    return authorName;
  }
}

// 댓글 모델
class Comment {
  final int id;
  final int postId;
  final int? parentCommentId; // null이면 댓글, 값이 있으면 대댓글
  final String authorId;
  final String authorName;
  final String? authorDepartment;
  final int? anonymousNumber; // 익명 번호 (익명일 때만 사용)
  final String content;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final int likeCount;
  final bool isDeleted; // 삭제된 댓글인지
  final bool isLikedByMe;
  final bool isMine;
  final List<Comment> replies; // 대댓글 목록

  Comment({
    required this.id,
    required this.postId,
    this.parentCommentId,
    required this.authorId,
    required this.authorName,
    this.authorDepartment,
    this.anonymousNumber,
    required this.content,
    required this.createdAt,
    this.updatedAt,
    required this.likeCount,
    required this.isDeleted,
    required this.isLikedByMe,
    required this.isMine,
    this.replies = const [],
  });

  factory Comment.fromJson(Map<String, dynamic> json) {
    return Comment(
      id: json['id'] ?? 0,
      postId: json['post_id'] ?? 0,
      parentCommentId: json['parent_comment_id'],
      authorId: json['author_id'] ?? '',
      authorName: json['author_name'] ?? '익명',
      authorDepartment: json['author_department'],
      anonymousNumber: json['anonymous_number'],
      content: json['content'] ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'])
          : null,
      likeCount: json['like_count'] ?? 0,
      isDeleted: json['is_deleted'] ?? false,
      isLikedByMe: json['is_liked_by_me'] ?? false,
      isMine: json['is_mine'] ?? false,
      replies: json['replies'] != null
          ? (json['replies'] as List)
              .map((reply) => Comment.fromJson(reply))
              .toList()
          : [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'post_id': postId,
      'parent_comment_id': parentCommentId,
      'author_id': authorId,
      'author_name': authorName,
      'author_department': authorDepartment,
      'anonymous_number': anonymousNumber,
      'content': content,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
      'like_count': likeCount,
      'is_deleted': isDeleted,
      'is_liked_by_me': isLikedByMe,
      'is_mine': isMine,
      'replies': replies.map((reply) => reply.toJson()).toList(),
    };
  }

  // 삭제된 댓글 표시
  String getDisplayContent() {
    return isDeleted ? '삭제된 댓글입니다.' : content;
  }

  // 작성자 표시 (익명 번호 포함)
  String getAuthorDisplay() {
    // anonymousNumber가 있으면 숫자만 추가 (서버에서 author_name에 이미 "익명" 포함)
    if (anonymousNumber != null && authorName == '익명') {
      return '익명$anonymousNumber';
    }
    return authorName;
  }
}
