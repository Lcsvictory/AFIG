// 학교 공지사항 모델

class Notice {
  final String id;
  final String title;
  final bool isImportant;
  final String date;
  final int views;
  final int attachments;
  final String url;

  Notice({
    required this.id,
    required this.title,
    required this.isImportant,
    required this.date,
    required this.views,
    required this.attachments,
    required this.url,
  });

  factory Notice.fromJson(Map<String, dynamic> json) {
    return Notice(
      id: json['id']?.toString() ?? '',
      title: json['title'] ?? '',
      isImportant: json['is_important'] ?? false,
      date: json['date'] ?? '',
      views: json['views'] ?? 0,
      attachments: json['attachments'] ?? 0,
      url: json['url'] ?? '',
    );
  }
}

// 검색 타입 enum
enum NoticeSearchType {
  title('sj', '제목'),
  writer('writer', '작성자'),
  content('cn', '내용');

  final String value;
  final String displayName;

  const NoticeSearchType(this.value, this.displayName);
}

// API 응답 모델
class NoticeResponse {
  final bool success;
  final NoticePagination pagination;
  final List<Notice> notices;

  NoticeResponse({
    required this.success,
    required this.pagination,
    required this.notices,
  });

  factory NoticeResponse.fromJson(Map<String, dynamic> json) {
    return NoticeResponse(
      success: json['success'] ?? false,
      pagination: NoticePagination.fromJson(json['pagination'] ?? {}),
      notices: (json['notices'] as List<dynamic>?)
              ?.map((item) => Notice.fromJson(item))
              .toList() ??
          [],
    );
  }
}

class NoticePagination {
  final int currentPage;
  final int pageSize;
  final int noticeCount;
  final bool hasNext;

  NoticePagination({
    required this.currentPage,
    required this.pageSize,
    required this.noticeCount,
    required this.hasNext,
  });

  factory NoticePagination.fromJson(Map<String, dynamic> json) {
    return NoticePagination(
      currentPage: json['current_page'] ?? 1,
      pageSize: json['page_size'] ?? 10,
      noticeCount: json['notice_count'] ?? 0,
      hasNext: json['has_next'] ?? false,
    );
  }
}
