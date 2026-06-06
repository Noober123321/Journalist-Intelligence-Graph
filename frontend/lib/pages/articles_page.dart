import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/detail_dialogs.dart';
import '../widgets/shared_widgets.dart';

class ArticlesPage extends StatefulWidget {
  final Function(String) onAuthorTap;
  final Function(String) onTopicTap;
  final Function(String) onEntityTap;

  const ArticlesPage({
    super.key,
    required this.onAuthorTap,
    required this.onTopicTap,
    required this.onEntityTap,
  });

  @override
  State<ArticlesPage> createState() => _ArticlesPageState();
}

class _ArticlesPageState extends State<ArticlesPage> {
  String _searchQuery = '';
  String _filter = 'all';
  String _sortBy = 'date_newest';

  List<Article> get _filteredArticles {
    var list = AppData.articles.where((a) {
      final matchesSearch = a.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          a.authorName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          a.publisher.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesFilter = _filter == 'all'
          ? true
          : _filter == 'positive'
              ? a.sentiment >= 0.6
              : _filter == 'negative'
                  ? a.sentiment <= 0.4
                  : a.sentiment > 0.4 && a.sentiment < 0.6;

      return matchesSearch && matchesFilter;
    }).toList();

    switch (_sortBy) {
      case 'title_asc':
        list.sort((a, b) => a.title.compareTo(b.title));
        break;
      case 'title_desc':
        list.sort((a, b) => b.title.compareTo(a.title));
        break;
      case 'sentiment_asc':
        list.sort((a, b) => a.sentiment.compareTo(b.sentiment));
        break;
      case 'sentiment_desc':
        list.sort((a, b) => b.sentiment.compareTo(a.sentiment));
        break;
      case 'date_oldest':
        list.sort((a, b) => a.date.compareTo(b.date));
        break;
      case 'date_newest':
        list.sort((a, b) => b.date.compareTo(a.date));
        break;
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.backgroundCanvas,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            const Text(
              'Articles',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Browse articles from the graph database',
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 16),

            // Filter & Sort + search row
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const Text(
                    'Sort:',
                    style: TextStyle(fontSize: 12, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(width: 8),
                  SortChipWidget(
                    label: 'Title A-Z',
                    isSelected: _sortBy == 'title_asc',
                    onTap: () => setState(() => _sortBy = 'title_asc'),
                  ),
                  SortChipWidget(
                    label: 'Title Z-A',
                    isSelected: _sortBy == 'title_desc',
                    onTap: () => setState(() => _sortBy = 'title_desc'),
                  ),
                  SortChipWidget(
                    label: 'Sentiment Low-High',
                    isSelected: _sortBy == 'sentiment_asc',
                    onTap: () => setState(() => _sortBy = 'sentiment_asc'),
                  ),
                  SortChipWidget(
                    label: 'Sentiment High-Low',
                    isSelected: _sortBy == 'sentiment_desc',
                    onTap: () => setState(() => _sortBy = 'sentiment_desc'),
                  ),
                  SortChipWidget(
                    label: 'Date Oldest',
                    isSelected: _sortBy == 'date_oldest',
                    onTap: () => setState(() => _sortBy = 'date_oldest'),
                  ),
                  SortChipWidget(
                    label: 'Date Newest',
                    isSelected: _sortBy == 'date_newest',
                    onTap: () => setState(() => _sortBy = 'date_newest'),
                  ),
                  const SizedBox(width: 16),
                  const Text(
                    'Filter:',
                    style: TextStyle(fontSize: 12, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(width: 8),
                  FilterChipWidget(
                    label: 'All',
                    isSelected: _filter == 'all',
                    onTap: () => setState(() => _filter = 'all'),
                  ),
                  const SizedBox(width: 8),
                  FilterChipWidget(
                    label: 'Positive',
                    isSelected: _filter == 'positive',
                    onTap: () => setState(() => _filter = 'positive'),
                  ),
                  const SizedBox(width: 8),
                  FilterChipWidget(
                    label: 'Neutral',
                    isSelected: _filter == 'neutral',
                    onTap: () => setState(() => _filter = 'neutral'),
                  ),
                  const SizedBox(width: 8),
                  FilterChipWidget(
                    label: 'Negative',
                    isSelected: _filter == 'negative',
                    onTap: () => setState(() => _filter = 'negative'),
                  ),
                  const SizedBox(width: 16),
                  CompactSearchBar(
                    hintText: 'Search articles...',
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // List
            Expanded(
              child: ListView.builder(
                itemCount: _filteredArticles.length,
                itemBuilder: (context, index) {
                  final article = _filteredArticles[index];
                  return _buildArticleRow(article);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildArticleRow(Article article) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          DetailDialogs.showArticleDetail(context, article);
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.cardBackground,
            borderRadius: BorderRadius.circular(AppTheme.cardRadius),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      article.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  SentimentBadge(sentiment: article.sentiment),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  // Show all authors for co-authored articles
                  ...article.authors.asMap().entries.map((entry) {
                    final author = entry.value;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () => widget.onAuthorTap(author.id),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryPurpleLight,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.person, size: 12, color: AppTheme.primaryPurple),
                                const SizedBox(width: 4),
                                Text(
                                  author.name,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.primaryPurple,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  if (article.authors.isEmpty) ...[
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () => widget.onAuthorTap(article.authorId),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryPurpleLight,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.person, size: 12, color: AppTheme.primaryPurple),
                              const SizedBox(width: 4),
                              Text(
                                article.authorName,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.primaryPurple,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 12),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.newspaper, size: 14, color: AppTheme.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        article.publisher,
                        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.calendar_today, size: 14, color: AppTheme.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        article.date.toIso8601String().split('T')[0],
                        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TopicChip(
                label: article.topic,
                onTap: () => widget.onTopicTap(article.topic),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
