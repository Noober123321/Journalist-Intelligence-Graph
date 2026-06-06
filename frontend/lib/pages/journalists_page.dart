import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/data_service.dart';
import '../theme.dart';
import '../widgets/detail_dialogs.dart';
import '../widgets/shared_widgets.dart';

class JournalistsPage extends StatefulWidget {
  final Function(String) onJournalistTap;
  final String? preselectedId;

  const JournalistsPage({
    super.key,
    required this.onJournalistTap,
    this.preselectedId,
  });

  @override
  State<JournalistsPage> createState() => _JournalistsPageState();
}

class _JournalistsPageState extends State<JournalistsPage> {
  String _searchQuery = '';
  String _sortBy = 'name_asc';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.preselectedId != null) {
        Journalist? journalist;
        try {
          journalist = AppData.journalists.firstWhere(
            (j) => j.id == widget.preselectedId,
          );
        } catch (_) {
          journalist = null;
        }
        final j = journalist;
        if (j != null) {
          DetailDialogs.showJournalistDetail(context, j);
        }
      }
    });
  }

  List<Journalist> get _filteredJournalists {
    var list = AppData.journalists.where((j) {
      return j.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          j.topics.any((t) => t.toLowerCase().contains(_searchQuery.toLowerCase()));
    }).toList();

    switch (_sortBy) {
      case 'name_asc':
        list.sort((a, b) => a.name.compareTo(b.name));
        break;
      case 'name_desc':
        list.sort((a, b) => b.name.compareTo(a.name));
        break;
      case 'sentiment_asc':
        list.sort((a, b) => a.avgSentiment.compareTo(b.avgSentiment));
        break;
      case 'sentiment_desc':
        list.sort((a, b) => b.avgSentiment.compareTo(a.avgSentiment));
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
            // Header row
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Journalist Profiles',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Explore journalist profiles from the Neo4j graph database',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 280,
                  child: TextField(
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: InputDecoration(
                      hintText: 'Search journalists by name or topic...',
                      prefixIcon: const Icon(Icons.search, size: 18, color: AppTheme.textSecondary),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppTheme.borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppTheme.borderColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppTheme.primaryPurple),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Sort chips
            Row(
              children: [
                SortChipWidget(
                  label: 'Name A-Z',
                  isSelected: _sortBy == 'name_asc',
                  onTap: () => setState(() => _sortBy = 'name_asc'),
                ),
                SortChipWidget(
                  label: 'Name Z-A',
                  isSelected: _sortBy == 'name_desc',
                  onTap: () => setState(() => _sortBy = 'name_desc'),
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
              ],
            ),
            const SizedBox(height: 24),

            // Grid
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth > 1200
                      ? 3
                      : constraints.maxWidth > 800
                          ? 2
                          : 1;
                  return GridView.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                      childAspectRatio: 2.8,
                    ),
                    itemCount: _filteredJournalists.length,
                    itemBuilder: (context, index) {
                      final j = _filteredJournalists[index];
                      return _buildJournalistCard(j);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJournalistCard(Journalist j) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () async {
          final wasDeleted = await DetailDialogs.showJournalistDetail(context, j);
          if (wasDeleted && mounted) {
            setState(() {});
          }
        },
        child: Container(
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
                  AvatarBadge(initial: j.initial),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      j.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _confirmDelete(j),
                    icon: const Icon(Icons.delete_outline, size: 18, color: AppTheme.sentimentNegative),
                    tooltip: 'Delete journalist',
                    splashRadius: 20,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Articles',
                        style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                      ),
                      Text(
                        '${j.articleCount}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 24),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Avg Sentiment',
                        style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                      ),
                      Text(
                        j.avgSentiment.toStringAsFixed(2),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: j.avgSentiment >= 0.6
                              ? AppTheme.sentimentPositive
                              : j.avgSentiment <= 0.4
                                  ? AppTheme.sentimentNegative
                                  : AppTheme.sentimentNeutral,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: j.topics.map((t) => TopicChip(label: t, onTap: () => DetailDialogs.showTopicDetail(context, t))).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Journalist j) async {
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

    final success = await DataService.deleteJournalist(j.id);
    if (success) {
      await DataService.loadAllData();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Journalist deleted successfully'),
            backgroundColor: AppTheme.primaryPurple,
          ),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to delete journalist')),
        );
      }
    }
  }
}
