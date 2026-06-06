import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/detail_dialogs.dart';
import '../widgets/shared_widgets.dart';

/// Persistent side panel that displays rich details for the currently selected
/// graph node (journalist, article, or entity).
///
/// All navigable elements (author names, topics, entity chips, article rows)
/// are tappable and open the unified detail dialog.
class DetailsPanel extends StatelessWidget {
  final GraphNodeModel? selectedNode;
  final Function(String)? onJournalistTap;
  final Function(String)? onTopicTap;
  final Function(String)? onEntityTap;

  const DetailsPanel({
    super.key,
    this.selectedNode,
    this.onJournalistTap,
    this.onTopicTap,
    this.onEntityTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          left: BorderSide(color: AppTheme.borderColor),
        ),
      ),
      child: selectedNode == null ? _buildEmptyState() : _buildNodeDetails(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.touch_app_outlined,
              size: 40,
              color: AppTheme.textSecondary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            Text(
              'Select a node to view details',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNodeDetails() {
    final node = selectedNode!;
    return Builder(
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(node),
            const SizedBox(height: 20),
            _buildContent(node, context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(GraphNodeModel node) {
    final title = _resolveTitle(node);
    final subtitle = _resolveSubtitle(node);
    final color = _resolveColor(node);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'NODE DETAILS',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: AppTheme.textSecondary,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.12),
                border: Border.all(color: color.withValues(alpha: 0.3)),
              ),
              child: Center(
                child: _buildAvatarContent(node, color),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAvatarContent(GraphNodeModel node, Color color) {
    if (node.isJournalist) {
      final j = AppData.getJournalistById(node.domainId);
      return Text(
        j?.initial ?? node.label,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      );
    }
    if (node.isArticle) {
      return Icon(Icons.article_outlined, size: 22, color: color);
    }
    return Icon(node.displayIcon, size: 22, color: color);
  }

  Widget _buildContent(GraphNodeModel node, BuildContext context) {
    if (node.isJournalist) return _buildJournalistDetails(node, context);
    if (node.isArticle) return _buildArticleDetails(node, context);
    return _buildEntityDetails(node, context);
  }

  Widget _buildJournalistDetails(GraphNodeModel node, BuildContext context) {
    final j = AppData.getJournalistById(node.domainId);
    if (j == null) return const SizedBox.shrink();

    final articles = AppData.getArticlesByAuthor(j.id);
    final sentimentColor = j.avgSentiment >= 0.6
        ? AppTheme.sentimentPositive
        : j.avgSentiment <= 0.4
            ? AppTheme.sentimentNegative
            : AppTheme.sentimentNeutral;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSummaryCard(
          'Journalist profile covering topics such as ${j.topics.join(", ")}. '
          'Published ${j.articleCount} articles with an average sentiment of ${j.avgSentiment.toStringAsFixed(2)}.',
        ),
        const SizedBox(height: 20),
        _buildStatRow('Articles', '${j.articleCount}', Icons.article_outlined),
        const SizedBox(height: 12),
        _buildStatRow('Avg Sentiment', j.avgSentiment.toStringAsFixed(2), Icons.sentiment_satisfied_outlined, valueColor: sentimentColor),
        const SizedBox(height: 12),
        _buildStatRow('Topics', j.topics.length.toString(), Icons.topic_outlined),
        const SizedBox(height: 12),
        // Clickable topic chips
        if (j.topics.isNotEmpty) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: j.topics.map((t) => TopicChip(
              label: t,
              onTap: () => DetailDialogs.showTopicDetail(context, t),
            )).toList(),
          ),
          const SizedBox(height: 20),
        ],
        _buildSectionTitle('Recent Articles'),
        const SizedBox(height: 8),
        ...articles.take(3).map((a) => _buildMiniArticleRow(a, context)),
      ],
    );
  }

  Widget _buildArticleDetails(GraphNodeModel node, BuildContext context) {
    final a = AppData.getArticleById(node.domainId);
    if (a == null) return const SizedBox.shrink();

    final sentimentColor = a.sentiment >= 0.6
        ? AppTheme.sentimentPositive
        : a.sentiment <= 0.4
            ? AppTheme.sentimentNegative
            : AppTheme.sentimentNeutral;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSummaryCard(
          '"${a.title}" published in ${a.publisher} on ${_fmt(a.date)}. '
          'Written by ${a.authorName} covering ${a.topic}.',
        ),
        const SizedBox(height: 20),
        // Clickable authors (supports multiple)
        _buildAuthorsRow(a, context),
        const SizedBox(height: 12),
        // Clickable topic
        _buildClickableStatRow(
          label: 'Topic',
          value: a.topic,
          icon: Icons.topic_outlined,
          onTap: () => DetailDialogs.showTopicDetail(context, a.topic),
        ),
        const SizedBox(height: 12),
        _buildStatRow('Sentiment', a.sentiment.toStringAsFixed(2), Icons.sentiment_satisfied_outlined, valueColor: sentimentColor),
        const SizedBox(height: 12),
        _buildStatRow('Date', _fmt(a.date), Icons.calendar_today_outlined),
        const SizedBox(height: 12),
        _buildStatRow('Publisher', a.publisher, Icons.newspaper_outlined),
        if (a.mentionedEntities.isNotEmpty) ...[
          const SizedBox(height: 20),
          _buildSectionTitle('Mentioned Entities'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: a.mentionedEntities.map((e) {
              return _buildEntityChip(
                label: '${e.name} (${e.type})',
                onTap: () {
                  final entity = AppData.getEntityByName(e.name);
                  if (entity != null) {
                    DetailDialogs.showEntityDetail(context, entity);
                  }
                },
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildEntityDetails(GraphNodeModel node, BuildContext context) {
    final e = AppData.getEntityById(node.domainId);
    if (e == null) return const SizedBox.shrink();

    final articles = AppData.getArticlesByEntity(e.name);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSummaryCard(
          '${e.name} is a ${e.type.toLowerCase()} mentioned across ${e.mentions} articles.',
        ),
        const SizedBox(height: 20),
        _buildStatRow('Type', e.type, Icons.label_outline),
        const SizedBox(height: 12),
        _buildStatRow('Mentions', '${e.mentions}', Icons.format_quote_outlined),
        const SizedBox(height: 12),
        _buildStatRow('Connected Articles', '${articles.length}', Icons.link_outlined),
        const SizedBox(height: 20),
        _buildSectionTitle('Appears In'),
        const SizedBox(height: 8),
        ...articles.take(3).map((a) => _buildMiniArticleRow(a, context)),
      ],
    );
  }

  Widget _buildSummaryCard(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.backgroundCanvas,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: AppTheme.textMuted,
          height: 1.5,
        ),
      ),
    );
  }

  Widget _buildStatRow(String label, String value, IconData icon, {Color? valueColor}) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.textSecondary),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: valueColor ?? AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  /// A stat row where the value is tappable (e.g. author name, topic).
  Widget _buildClickableStatRow({
    required String label,
    required String value,
    required IconData icon,
    VoidCallback? onTap,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.textSecondary),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        if (onTap != null)
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.primaryPurpleLight,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppTheme.primaryPurple.withValues(alpha: 0.2)),
                ),
                child: Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primaryPurple,
                  ),
                ),
              ),
            ),
          )
        else
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
      ],
    );
  }

  /// Shows all authors of an article as a row of clickable chips.
  Widget _buildAuthorsRow(Article a, BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.person_outline, size: 16, color: AppTheme.textSecondary),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            a.authors.length > 1 ? 'Authors' : 'Author',
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 6,
            runSpacing: 6,
            children: a.authors.map((auth) {
              return MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () {
                    final j = AppData.getJournalistById(auth.id);
                    if (j != null) {
                      DetailDialogs.showJournalistDetail(context, j);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryPurpleLight,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppTheme.primaryPurple.withValues(alpha: 0.2)),
                    ),
                    child: Text(
                      auth.name,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryPurple,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildEntityChip({required String label, VoidCallback? onTap}) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.entityTypeBg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          color: AppTheme.entityTypeColor,
          fontWeight: FontWeight.w500,
        ),
      ),
    );

    if (onTap != null) {
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: chip,
        ),
      );
    }
    return chip;
  }

  Widget _buildSectionTitle(String text) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        color: AppTheme.textSecondary,
        letterSpacing: 1.0,
      ),
    );
  }

  Widget _buildMiniArticleRow(Article a, BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => DetailDialogs.showArticleDetail(context, a),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.backgroundCanvas,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  a.title,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: a.sentiment >= 0.6
                      ? AppTheme.sentimentPositive
                      : a.sentiment <= 0.4
                          ? AppTheme.sentimentNegative
                          : AppTheme.sentimentNeutral,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _resolveTitle(GraphNodeModel node) {
    if (node.isJournalist) {
      final j = AppData.getJournalistById(node.domainId);
      return j?.name ?? node.label;
    }
    if (node.isArticle) {
      final a = AppData.getArticleById(node.domainId);
      return a?.title ?? node.label;
    }
    return node.label;
  }

  String? _resolveSubtitle(GraphNodeModel node) {
    if (node.isJournalist) return 'Journalist';
    if (node.isArticle) return 'Article';
    if (node.isEntity) return node.entityType ?? 'Entity';
    return null;
  }

  Color _resolveColor(GraphNodeModel node) {
    if (node.isJournalist) return AppTheme.primaryPurple;
    if (node.isArticle) return Colors.blue;
    return AppTheme.entityTypeColor;
  }

  String _fmt(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
