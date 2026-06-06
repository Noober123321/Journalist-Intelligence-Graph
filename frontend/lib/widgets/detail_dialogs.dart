import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/data_service.dart';
import '../theme.dart';
import '../widgets/shared_widgets.dart';

/// Unified dialog wrapper that hosts Journalist, Article, and Entity views
/// inside a single modal with an internal navigation stack and a Back button.
class DetailDialogs {
  static Future<bool> showJournalistDetail(BuildContext context, Journalist journalist) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _UnifiedDetailDialog(
        initialPage: _DialogPage.journalist(journalist.id),
      ),
    );
    return result == true;
  }

  static Future<void> showArticleDetail(BuildContext context, Article article) async {
    await showDialog(
      context: context,
      builder: (dialogContext) => _UnifiedDetailDialog(
        initialPage: _DialogPage.article(article.id),
      ),
    );
  }

  static Future<void> showEntityDetail(BuildContext context, Entity entity) async {
    await showDialog(
      context: context,
      builder: (dialogContext) => _UnifiedDetailDialog(
        initialPage: _DialogPage.entity(entity.name),
      ),
    );
  }

  static Future<void> showTopicDetail(BuildContext context, String topicName) async {
    await showDialog(
      context: context,
      builder: (dialogContext) => _UnifiedDetailDialog(
        initialPage: _DialogPage.topic(topicName),
      ),
    );
  }
}

/// Immutable data class representing a "page" inside the dialog.
class _DialogPage {
  final String type; // 'journalist' | 'article' | 'entity' | 'topic'
  final String? journalistId;
  final String? articleId;
  final String? entityName;
  final String? topicName;

  const _DialogPage._({required this.type, this.journalistId, this.articleId, this.entityName, this.topicName});

  factory _DialogPage.journalist(String id) => _DialogPage._(type: 'journalist', journalistId: id);
  factory _DialogPage.article(String id) => _DialogPage._(type: 'article', articleId: id);
  factory _DialogPage.entity(String name) => _DialogPage._(type: 'entity', entityName: name);
  factory _DialogPage.topic(String name) => _DialogPage._(type: 'topic', topicName: name);

  @override
  bool operator ==(Object other) =>
      other is _DialogPage &&
      other.type == type &&
      other.journalistId == journalistId &&
      other.articleId == articleId &&
      other.entityName == entityName &&
      other.topicName == topicName;

  @override
  int get hashCode => Object.hash(type, journalistId, articleId, entityName, topicName);
}

/// The actual dialog widget. Maintains a stack of [_DialogPage] and renders
/// the top one with a header that shows Back / Close controls.
class _UnifiedDetailDialog extends StatefulWidget {
  final _DialogPage initialPage;

  const _UnifiedDetailDialog({required this.initialPage});

  @override
  State<_UnifiedDetailDialog> createState() => _UnifiedDetailDialogState();
}

class _UnifiedDetailDialogState extends State<_UnifiedDetailDialog> {
  final List<_DialogPage> _stack = [];
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _stack.add(widget.initialPage);
  }

  void _push(_DialogPage page) {
    setState(() => _stack.add(page));
  }

  void _pop() {
    if (_stack.length > 1) {
      setState(() => _stack.removeLast());
    }
  }

  void _close() {
    Navigator.of(context).pop();
  }

  Future<void> _handleDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Journalist'),
        content: const Text(
          'Are you sure? This will remove the journalist, all their articles, and any unused entities.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.sentimentNegative),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final current = _stack.last;
    if (current.type != 'journalist' || current.journalistId == null) return;

    setState(() => _isDeleting = true);
    final success = await DataService.deleteJournalist(current.journalistId!);
    setState(() => _isDeleting = false);

    if (!mounted) return;

    if (success) {
      await DataService.loadAllData();
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to delete journalist')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _stack.last;
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 520,
        padding: const EdgeInsets.all(24),
        constraints: const BoxConstraints(maxHeight: 700),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            const SizedBox(height: 16),
            Flexible(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: child,
                ),
                child: _isDeleting
                    ? const Center(
                        key: ValueKey('deleting'),
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    : _buildContent(current),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final canGoBack = _stack.length > 1;
    return Row(
      children: [
        if (canGoBack)
          IconButton(
            onPressed: _pop,
            icon: const Icon(Icons.arrow_back, size: 20),
            tooltip: 'Back',
          )
        else
          const SizedBox(width: 40),
        const Spacer(),
        IconButton(
          onPressed: _close,
          icon: const Icon(Icons.close, size: 20),
          tooltip: 'Close',
        ),
      ],
    );
  }

  Widget _buildContent(_DialogPage page) {
    switch (page.type) {
      case 'journalist':
        return _JournalistView(
          key: ValueKey(page),
          journalistId: page.journalistId!,
          onArticleTap: (articleId) => _push(_DialogPage.article(articleId)),
          onTopicTap: (topicName) => _push(_DialogPage.topic(topicName)),
          onDelete: _handleDelete,
        );
      case 'article':
        return _ArticleView(
          key: ValueKey(page),
          articleId: page.articleId!,
          onAuthorTap: (journalistId) => _push(_DialogPage.journalist(journalistId)),
          onEntityTap: (entityName) => _push(_DialogPage.entity(entityName)),
          onTopicTap: (topicName) => _push(_DialogPage.topic(topicName)),
        );
      case 'entity':
        return _EntityView(
          key: ValueKey(page),
          entityName: page.entityName!,
          onArticleTap: (articleId) => _push(_DialogPage.article(articleId)),
        );
      case 'topic':
        return _TopicView(
          key: ValueKey(page),
          topicName: page.topicName!,
          onArticleTap: (articleId) => _push(_DialogPage.article(articleId)),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

// ---------------------------------------------------------------------------
// Sub-views
// ---------------------------------------------------------------------------

class _JournalistView extends StatelessWidget {
  final String journalistId;
  final Function(String) onArticleTap;
  final Function(String) onTopicTap;
  final VoidCallback onDelete;

  const _JournalistView({
    super.key,
    required this.journalistId,
    required this.onArticleTap,
    required this.onTopicTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final journalist = AppData.getJournalistById(journalistId);
    if (journalist == null) {
      return const Text('Journalist not found', style: TextStyle(color: AppTheme.textSecondary));
    }

    final articles = AppData.getArticlesByAuthor(journalist.id);

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              AvatarBadge(initial: journalist.initial, size: 48),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      journalist.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      '${journalist.articleCount} articles',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline, size: 20, color: AppTheme.sentimentNegative),
                tooltip: 'Delete journalist',
              ),
            ],
          ),
          const SizedBox(height: 16),
          SentimentBadge(sentiment: journalist.avgSentiment, showLabel: true),
          const SizedBox(height: 24),

          // Topics
          const Text(
            'Topics',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: journalist.topics.map((t) => TopicChip(label: t, onTap: () => onTopicTap(t))).toList(),
          ),
          const SizedBox(height: 24),

          // Articles
          const Text(
            'Articles',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          ...articles.map((article) {
            return InkWell(
              onTap: () => onArticleTap(article.id),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: AppTheme.borderColor),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            article.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${article.publisher} | ${article.date.toIso8601String().split('T')[0]}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SentimentBadge(sentiment: article.sentiment),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _ArticleView extends StatelessWidget {
  final String articleId;
  final Function(String) onAuthorTap;
  final Function(String) onEntityTap;
  final Function(String) onTopicTap;

  const _ArticleView({
    super.key,
    required this.articleId,
    required this.onAuthorTap,
    required this.onEntityTap,
    required this.onTopicTap,
  });

  @override
  Widget build(BuildContext context) {
    final article = AppData.getArticleById(articleId);
    if (article == null) {
      return const Text('Article not found', style: TextStyle(color: AppTheme.textSecondary));
    }

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Article Detail',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            article.title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 12),

          // Meta row
          Wrap(
            spacing: 12,
            children: [
              InkWell(
                onTap: () => onAuthorTap(article.authorId),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryPurpleLight,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    article.authorName,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.primaryPurple,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.newspaper, size: 14, color: AppTheme.textSecondary),
                  const SizedBox(width: 4),
                  Text(article.publisher, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                ],
              ),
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
          const SizedBox(height: 16),

          SentimentBadge(sentiment: article.sentiment, showLabel: true),
          const SizedBox(height: 24),

          // Topics
          const Text(
            'Topics',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          TopicChip(label: article.topic, onTap: () => onTopicTap(article.topic)),
          const SizedBox(height: 24),

          // Mentioned Entities
          const Text(
            'Mentioned Entities',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: article.mentionedEntities.map((e) {
              return InkWell(
                onTap: () => onEntityTap(e.name),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.entityTypeBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${e.name} (${e.type})',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.entityTypeColor,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          if (article.url != null) ...[
            const SizedBox(height: 16),
            SelectableText(
              article.url!,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.primaryPurple,
                decoration: TextDecoration.underline,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EntityView extends StatelessWidget {
  final String entityName;
  final Function(String) onArticleTap;

  const _EntityView({
    super.key,
    required this.entityName,
    required this.onArticleTap,
  });

  @override
  Widget build(BuildContext context) {
    final entity = AppData.getEntityByName(entityName);
    // Resolve articles from the global AppData so the list is always complete.
    final articles = AppData.getArticlesByEntity(entityName);
    final mentionCount = entity?.mentions ?? articles.length;

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.entityTypeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  entity?.icon ?? Icons.label,
                  size: 20,
                  color: AppTheme.entityTypeColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entityName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      entity?.type ?? 'Entity',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.entityTypeColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppTheme.primaryPurpleLight,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '$mentionCount mentions across articles',
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.primaryPurple,
              ),
            ),
          ),
          const SizedBox(height: 24),

          const Text(
            'Mentioned in Articles',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          ...articles.map((article) {
            return InkWell(
              onTap: () => onArticleTap(article.id),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: AppTheme.borderColor),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      article.title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${article.authorName} | ${article.publisher} | ${article.date.toIso8601String().split('T')[0]}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          if (articles.isEmpty)
            const Text(
              'No articles found.',
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
        ],
      ),
    );
  }
}

class _TopicView extends StatelessWidget {
  final String topicName;
  final Function(String) onArticleTap;

  const _TopicView({
    super.key,
    required this.topicName,
    required this.onArticleTap,
  });

  @override
  Widget build(BuildContext context) {
    final articles = AppData.getArticlesByTopic(topicName);

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.folder,
                  size: 20,
                  color: Color(0xFF9A3412),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      topicName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      '${articles.length} articles',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Articles',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          ...articles.map((article) {
            return InkWell(
              onTap: () => onArticleTap(article.id),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: AppTheme.borderColor),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            article.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${article.authorName} | ${article.publisher} | ${article.date.toIso8601String().split('T')[0]}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SentimentBadge(sentiment: article.sentiment),
                  ],
                ),
              ),
            );
          }),
          if (articles.isEmpty)
            const Text(
              'No articles found.',
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
        ],
      ),
    );
  }
}
