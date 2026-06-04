import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme.dart';

/// Base wrapper that applies opacity transitions, hit-testing and hover
/// tooltips for any node in the graph.
class GraphNodeWidget extends StatelessWidget {
  final GraphNodeModel node;
  final double opacity;
  final bool isSelected;
  final VoidCallback onTap;

  const GraphNodeWidget({
    super.key,
    required this.node,
    required this.opacity,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: node.position.dx - node.radius,
      top: node.position.dy - node.radius,
      child: IgnorePointer(
        ignoring: opacity < 0.1,
        child: Opacity(
          opacity: opacity,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: onTap,
              child: SizedBox(
                width: node.radius * 2,
                height: node.radius * 2,
                child: Center(
                  child: Tooltip(
                    message: _tooltipText(),
                    waitDuration: Duration.zero,
                    showDuration: const Duration(seconds: 5),
                    preferBelow: false,
                    child: _buildNodeContent(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _tooltipText() {
    switch (node.type) {
      case NodeType.journalist:
        final j = AppData.getJournalistById(node.domainId);
        if (j == null) return node.label;
        return 'Journalist: ${j.name}\n'
            'Articles: ${j.articleCount}\n'
            'Avg Sentiment: ${j.avgSentiment.toStringAsFixed(2)}\n'
            'Topics: ${j.topics.join(", ")}';
      case NodeType.article:
        final a = AppData.getArticleById(node.domainId);
        if (a == null) return node.label;
        return 'Article: ${a.title}\n'
            'Author: ${a.authorName}\n'
            'Topic: ${a.topic}\n'
            'Sentiment: ${a.sentiment.toStringAsFixed(2)}\n'
            'Date: ${_formatDate(a.date)}';
      case NodeType.entity:
        final e = AppData.getEntityById(node.domainId);
        if (e == null) return node.label;
        return 'Entity: ${e.name}\n'
            'Type: ${e.type}\n'
            'Mentions: ${e.mentions}\n'
            'Connected articles: ${e.articleIds.length}';
    }
  }

  String _formatDate(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  Widget _buildNodeContent() {
    switch (node.type) {
      case NodeType.journalist:
        return _JournalistNode(node: node, isSelected: isSelected);
      case NodeType.article:
        return _ArticleNode(node: node, isSelected: isSelected);
      case NodeType.entity:
        return _EntityNode(node: node, isSelected: isSelected);
    }
  }
}

// ---------------------------------------------------------------------------
// Journalist Node
// ---------------------------------------------------------------------------
class _JournalistNode extends StatelessWidget {
  final GraphNodeModel node;
  final bool isSelected;

  const _JournalistNode({required this.node, required this.isSelected});

  @override
  Widget build(BuildContext context) {
    final size = node.radius * 2;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppTheme.primaryPurpleLight,
        border: Border.all(
          color: isSelected ? AppTheme.primaryPurple : AppTheme.primaryPurple.withValues(alpha: 0.6),
          width: isSelected ? 3 : 2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryPurple.withValues(alpha: isSelected ? 0.25 : 0.12),
            blurRadius: isSelected ? 12 : 6,
            spreadRadius: isSelected ? 2 : 0,
          ),
        ],
      ),
      child: Center(
        child: Text(
          node.label,
          style: TextStyle(
            fontSize: node.radius * 0.55,
            fontWeight: FontWeight.w700,
            color: AppTheme.primaryPurple,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Article Node
// ---------------------------------------------------------------------------
class _ArticleNode extends StatelessWidget {
  final GraphNodeModel node;
  final bool isSelected;

  const _ArticleNode({required this.node, required this.isSelected});

  @override
  Widget build(BuildContext context) {
    final width = node.radius * 2.6;
    final height = node.radius * 2.0;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE3F2FD),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isSelected ? Colors.blue.shade700 : Colors.blue.shade300,
          width: isSelected ? 2.5 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withValues(alpha: isSelected ? 0.25 : 0.10),
            blurRadius: isSelected ? 10 : 4,
            spreadRadius: isSelected ? 1 : 0,
          ),
        ],
      ),
      child: Center(
        child: Icon(
          Icons.article_outlined,
          size: node.radius * 0.9,
          color: Colors.blue.shade700,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Entity Node
// ---------------------------------------------------------------------------
class _EntityNode extends StatelessWidget {
  final GraphNodeModel node;
  final bool isSelected;

  const _EntityNode({required this.node, required this.isSelected});

  @override
  Widget build(BuildContext context) {
    final size = node.radius * 2;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppTheme.entityTypeBg,
        border: Border.all(
          color: isSelected ? AppTheme.entityTypeColor : AppTheme.entityTypeColor.withValues(alpha: 0.6),
          width: isSelected ? 2.5 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.entityTypeColor.withValues(alpha: isSelected ? 0.25 : 0.12),
            blurRadius: isSelected ? 10 : 4,
            spreadRadius: isSelected ? 1 : 0,
          ),
        ],
      ),
      child: Center(
        child: Icon(
          node.displayIcon,
          size: node.radius * 0.75,
          color: AppTheme.entityTypeColor,
        ),
      ),
    );
  }
}
