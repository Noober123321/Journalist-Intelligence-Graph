import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/graph_state.dart';
import '../theme.dart';
import '../widgets/details_panel.dart';
import '../widgets/filter_bar.dart';
import '../widgets/graph_view.dart';
import '../widgets/world_map_inset.dart';

class GraphPage extends StatefulWidget {
  const GraphPage({super.key});

  @override
  State<GraphPage> createState() => _GraphPageState();
}

class _GraphPageState extends State<GraphPage> {
  late final GraphState _graphState;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _graphState = GraphState();
    _searchController.addListener(() {
      _graphState.updateSearchQuery(_searchController.text);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _graphState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.backgroundCanvas,
      child: ListenableBuilder(
        listenable: _graphState,
        builder: (context, _) {
          final selectedNode = _graphState.selectedNodeId != null
              ? _graphState.getNode(_graphState.selectedNodeId!)
              : null;

          return Row(
            children: [
              // Main graph area
              Expanded(
                child: Column(
                  children: [
                    // Top filter & controls bar
                    FilterBar(
                      showJournalists: _graphState.showJournalists,
                      showArticles: _graphState.showArticles,
                      showEntities: _graphState.showEntities,
                      selectedTopic: _graphState.selectedTopic,
                      selectedTimeRange: _graphState.selectedTimeRange,
                      searchController: _searchController,
                      onToggleJournalists: (v) => _graphState.updateFilters(showJournalists: v),
                      onToggleArticles: (v) => _graphState.updateFilters(showArticles: v),
                      onToggleEntities: (v) => _graphState.updateFilters(showEntities: v),
                      onTopicChanged: (v) => _graphState.updateFilters(selectedTopic: v),
                      onTimeRangeChanged: (v) => _graphState.updateTimeRange(v),
                      onClearSelection: _graphState.selectedNodeId != null
                          ? () => _graphState.selectNode(null)
                          : null,
                    ),
                    // Graph canvas with overlays
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.all(16),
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
                              GraphView(state: _graphState),
                              // Legend overlay (bottom-left)
                              const Positioned(
                                bottom: 16,
                                left: 16,
                                child: _GraphLegend(),
                              ),
                              // World map inset (bottom-right)
                              const Positioned(
                                bottom: 16,
                                right: 16,
                                child: WorldMapInset(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Right-hand details panel
              DetailsPanel(selectedNode: selectedNode),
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
