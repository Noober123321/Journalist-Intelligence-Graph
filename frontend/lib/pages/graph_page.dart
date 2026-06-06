import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/graph_state.dart';
import '../theme.dart';
import '../widgets/details_panel.dart';
import '../widgets/filter_bar.dart';
import '../widgets/graph_view.dart';

class GraphPage extends StatefulWidget {
  final Function(String)? onJournalistTap;
  final Function(String)? onTopicTap;
  final Function(String)? onEntityTap;

  const GraphPage({
    super.key,
    this.onJournalistTap,
    this.onTopicTap,
    this.onEntityTap,
  });

  @override
  State<GraphPage> createState() => _GraphPageState();
}

class _GraphPageState extends State<GraphPage> {
  late final GraphState _graphState;
  final TextEditingController _searchController = TextEditingController();
  int _lastDataFingerprint = 0;

  int _computeDataFingerprint() {
    return AppData.journalists.length +
        AppData.articles.length * 31 +
        AppData.entities.length * 97 +
        AppData.topics.length * 113;
  }

  @override
  void initState() {
    super.initState();
    _graphState = GraphState();
    _searchController.addListener(() {
      _graphState.updateSearchQuery(_searchController.text);
    });
    _lastDataFingerprint = _computeDataFingerprint();
  }

  @override
  void didUpdateWidget(covariant GraphPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Rebuild graph whenever AppData contents actually changed.
    final currentFingerprint = _computeDataFingerprint();
    if (AppData.journalists.isNotEmpty && currentFingerprint != _lastDataFingerprint) {
      _lastDataFingerprint = currentFingerprint;
      _graphState.rebuildFromAppData();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _graphState.dispose();
    super.dispose();
  }

  void _clearAll() {
    _graphState.selectNode(null);
    _graphState.updateFilters(
      showJournalists: true,
      showArticles: true,
      showEntities: true,
      selectedTopic: 'All',
    );
    _graphState.updateTimeRange('All Time');
    _searchController.clear();
    _graphState.updateSearchQuery('');
  }

  @override
  Widget build(BuildContext context) {
    // If backend data hasn't arrived yet, show a local loading indicator.
    if (AppData.journalists.isEmpty) {
      return Container(
        color: AppTheme.backgroundCanvas,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryPurple),
              ),
              const SizedBox(height: 16),
              Text(
                'Waiting for graph data from backend...',
                style: TextStyle(fontSize: 14, color: AppTheme.textMuted),
              ),
            ],
          ),
        ),
      );
    }

    final state = _graphState;

    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 800;

    return Container(
      color: AppTheme.backgroundCanvas,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final selectedNode = state.selectedNodeId != null
              ? state.getNode(state.selectedNodeId!)
              : null;

          final hasActiveFilters =
              !state.showJournalists ||
              !state.showArticles ||
              !state.showEntities ||
              state.selectedTopic != 'All' ||
              state.selectedTimeRange != 'All Time' ||
              state.searchQuery.isNotEmpty ||
              state.selectedNodeId != null;

          return Row(
            children: [
              // Main graph area
              Expanded(
                child: Column(
                  children: [
                    // Top filter & controls bar
                    FilterBar(
                      showJournalists: state.showJournalists,
                      showArticles: state.showArticles,
                      showEntities: state.showEntities,
                      selectedTopic: state.selectedTopic,
                      selectedTimeRange: state.selectedTimeRange,
                      searchController: _searchController,
                      onToggleJournalists: (v) => state.updateFilters(showJournalists: v),
                      onToggleArticles: (v) => state.updateFilters(showArticles: v),
                      onToggleEntities: (v) => state.updateFilters(showEntities: v),
                      onTopicChanged: (v) => state.updateFilters(selectedTopic: v),
                      onTimeRangeChanged: (v) => state.updateTimeRange(v),
                      onClearSelection: hasActiveFilters ? _clearAll : null,
                    ),
                    // Graph canvas with overlays
                    Expanded(
                      child: Container(
                        margin: EdgeInsets.all(isDesktop ? 16 : 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                          border: Border.all(color: AppTheme.borderColor),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                          child: Stack(
                            children: [
                              // The network graph
                              GraphView(state: state),
                              // Legend overlay (bottom-left)
                              const Positioned(
                                bottom: 16,
                                left: 16,
                                child: _GraphLegend(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Right-hand details panel (hidden on mobile)
              if (isDesktop)
                DetailsPanel(
                  selectedNode: selectedNode,
                  onJournalistTap: widget.onJournalistTap,
                  onTopicTap: widget.onTopicTap,
                  onEntityTap: widget.onEntityTap,
                ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Inline Legend Widget
// ---------------------------------------------------------------------------
class _GraphLegend extends StatelessWidget {
  const _GraphLegend();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'LEGEND',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: AppTheme.textSecondary,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 8),
          _buildLegendItem(AppTheme.sentimentPositive, 'Sentiment >= 0.6'),
          const SizedBox(height: 6),
          _buildLegendItem(AppTheme.sentimentNegative, 'Sentiment <= 0.4'),
          const SizedBox(height: 6),
          _buildLegendItem(Colors.grey.shade400, 'Neutral / Entity'),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}
