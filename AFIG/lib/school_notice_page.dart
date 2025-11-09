import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'models/notice_models.dart';
import 'utils/storage.dart';

class SchoolNoticePage extends StatefulWidget {
  const SchoolNoticePage({super.key});

  @override
  State<SchoolNoticePage> createState() => _SchoolNoticePageState();
}

class _SchoolNoticePageState extends State<SchoolNoticePage> {
  final String _baseUrl = 'http://lcsvictory.cloud:5250';
  final _scrollController = ScrollController();

  List<Notice> _importantNotices = []; // 중요 공지 (상단 고정)
  List<Notice> _normalNotices = []; // 일반 공지
  bool _isLoading = false;
  bool _hasMore = true;
  int _currentPage = 1;
  
  NoticeSearchType? _searchType;
  String _searchKeyword = '';

  @override
  void initState() {
    super.initState();
    _loadNotices();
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
      print('스크롤 감지: isLoading=$_isLoading, hasMore=$_hasMore, currentPage=$_currentPage');
      if (!_isLoading && _hasMore) {
        print('추가 로드 시작');
        _loadMoreNotices();
      }
    }
  }

  // 공지사항 로드
  Future<void> _loadNotices({bool refresh = false}) async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      if (refresh) {
        _currentPage = 1;
        _importantNotices.clear();
        _normalNotices.clear();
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

      // URL 생성
      String url = '$_baseUrl/student/notices?page=$_currentPage';
      if (_searchType != null && _searchKeyword.isNotEmpty) {
        url += '&search_type=${_searchType!.value}&search_keyword=${Uri.encodeComponent(_searchKeyword)}';
      }

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final responseData = NoticeResponse.fromJson(
          jsonDecode(utf8.decode(response.bodyBytes)),
        );

        if (mounted) {
          setState(() {
            final newNotices = responseData.notices;
            
            // 응답이 비어있으면 무시 (가장 오래된 공지사항)
            if (newNotices.isEmpty) {
              _hasMore = false;
              return;
            }
            
            if (refresh) {
              // 첫 로드 시 중요 공지와 일반 공지 분리
              _importantNotices = newNotices.where((n) => n.isImportant).toList();
              _normalNotices = newNotices.where((n) => !n.isImportant).toList();
            } else {
              // 추가 로드 시에도 중요 공지와 일반 공지 분리하여 추가
              final newImportant = newNotices.where((n) => n.isImportant).toList();
              final newNormal = newNotices.where((n) => !n.isImportant).toList();
              
              // 중요 공지가 있으면 중요 공지 리스트에 추가
              if (newImportant.isNotEmpty) {
                _importantNotices.addAll(newImportant);
              }
              // 일반 공지 추가
              _normalNotices.addAll(newNormal);
            }
            
            // has_next로 다음 페이지 여부 확인
            _hasMore = responseData.pagination.hasNext;
          });
        }
      }
    } catch (e) {
      print('공지사항 로드 에러: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('공지사항을 불러오는데 실패했습니다')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // 더 많은 공지사항 로드
  Future<void> _loadMoreNotices() async {
    print('페이지 증가: $_currentPage -> ${_currentPage + 1}');
    _currentPage++;
    await _loadNotices();
  }

  // 외부 브라우저로 열기
  Future<void> _openNoticeUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('페이지를 열 수 없습니다')),
        );
      }
    }
  }

  // 검색 다이얼로그
  void _showSearchDialog() {
    NoticeSearchType selectedType = _searchType ?? NoticeSearchType.title;
    String searchText = _searchKeyword;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('공지사항 검색'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 검색 타입 선택
                  DropdownButtonFormField<NoticeSearchType>(
                    value: selectedType,
                    decoration: const InputDecoration(
                      labelText: '검색 조건',
                      border: OutlineInputBorder(),
                    ),
                    items: NoticeSearchType.values.map((type) {
                      return DropdownMenuItem(
                        value: type,
                        child: Text(type.displayName),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() {
                          selectedType = value;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  // 검색어 입력
                  TextField(
                    decoration: const InputDecoration(
                      labelText: '검색어',
                      border: OutlineInputBorder(),
                      hintText: '검색어를 입력하세요',
                    ),
                    onChanged: (value) {
                      searchText = value;
                    },
                    controller: TextEditingController(text: searchText),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    // 검색 초기화
                    setState(() {
                      _searchType = null;
                      _searchKeyword = '';
                    });
                    Navigator.pop(context);
                    _loadNotices(refresh: true);
                  },
                  child: const Text('초기화'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('취소'),
                ),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _searchType = selectedType;
                      _searchKeyword = searchText;
                    });
                    Navigator.pop(context);
                    _loadNotices(refresh: true);
                  },
                  child: const Text('검색'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('학교 공지'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: _showSearchDialog,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadNotices(refresh: true),
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _currentPage == 1) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_importantNotices.isEmpty && _normalNotices.isEmpty && !_isLoading) {
      return _buildEmptyState();
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: _importantNotices.length + _normalNotices.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        // 중요 공지
        if (index < _importantNotices.length) {
          return _buildNoticeCard(_importantNotices[index], isImportant: true);
        }
        
        // 일반 공지
        final normalIndex = index - _importantNotices.length;
        if (normalIndex < _normalNotices.length) {
          return _buildNoticeCard(_normalNotices[normalIndex], isImportant: false);
        }
        
        // 로딩 인디케이터
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        );
      },
    );
  }

  // 공지사항 카드
  Widget _buildNoticeCard(Notice notice, {required bool isImportant}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => _openNoticeUrl(notice.url),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            color: isImportant
                ? const Color(0xFFFFF9C4) // 연한 노란색
                : const Color(0xFFF3F4F6), // 회색
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 제목
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isImportant) ...[
                    const Icon(
                      Icons.campaign,
                      color: Color(0xFF1565C0),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      notice.title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: isImportant ? FontWeight.w700 : FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // 메타 정보
              Row(
                children: [
                  Text(
                    notice.date,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.black54,
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.visibility_outlined, size: 16, color: Colors.black54),
                  const SizedBox(width: 4),
                  Text(
                    '${notice.views}',
                    style: const TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                  if (notice.attachments > 0) ...[
                    const SizedBox(width: 12),
                    const Icon(Icons.attach_file, size: 16, color: Colors.black54),
                    const SizedBox(width: 4),
                    Text(
                      '${notice.attachments}',
                      style: const TextStyle(fontSize: 13, color: Colors.black54),
                    ),
                  ],
                ],
              ),
            ],
          ),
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
            Icons.campaign_outlined,
            size: 64,
            color: Colors.black26,
          ),
          const SizedBox(height: 16),
          Text(
            _searchKeyword.isNotEmpty ? '검색 결과가 없습니다' : '공지사항이 없습니다',
            style: const TextStyle(
              fontSize: 16,
              color: Colors.black54,
            ),
          ),
          if (_searchKeyword.isNotEmpty) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                setState(() {
                  _searchType = null;
                  _searchKeyword = '';
                });
                _loadNotices(refresh: true);
              },
              child: const Text('검색 초기화'),
            ),
          ],
        ],
      ),
    );
  }
}
