import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/graph_state.dart';
import '../theme.dart';
import '../widgets/graph_view.dart';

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
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Graph',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Visualize connections between journalists, articles, topics and entities',
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 20),

            // Filters
            ListenableBuilder(
              listenable: _graphState,
              builder: (context, _) {
                return Row(
                  children: [
                    _buildToggleChip(
                      'Journalists',
                      _graphState.showJournalists,
                      (v) => _graphState.updateFilters(showJournalists: v),
                    ),
                    const SizedBox(width: 8),
                    _buildToggleChip(
                      'Articles',
                      _graphState.showArticles,
                      (v) => _graphState.updateFilters(showArticles: v),
                    ),
                    const SizedBox(width: 8),
                    _buildToggleChip(
                      'Entities',
                      _graphState.showEntities,
                      (v) => _graphState.updateFilters(showEntities: v),
                    ),
                    const SizedBox(width: 16),
                    _buildSearchField(),
                    const SizedBox(width: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.borderColor),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _graphState.selectedTopic,
                          items: ['All', ...AppData.topics.map((t) => t.name)]
                              .map((t) => DropdownMenuItem(
                                    value: t,
                                    child: Text(t, style: const TextStyle(fontSize: 13)),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              _graphState.updateFilters(selectedTopic: v);
                            }
                          },
                        ),
                      ),
                    ),
                    if (_graphState.selectedNodeId != null) ...[
                      const SizedBox(width: 16),
                      _buildClearSelectionButton(),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 12),

            // Legend
            Row(
              children: [
                _buildLegendItem(AppTheme.sentimentPositive, 'Sentiment >= 0.6'),
                const SizedBox(width: 16),
                _buildLegendItem(AppTheme.sentimentNegative, 'Sentiment <= 0.4'),
                const SizedBox(width: 16),
                _buildLegendItem(Colors.grey, 'Neutral / Entity link'),
              ],
            ),
            const SizedBox(height: 20),

            // Graph canvas
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: GraphView(state: _graphState),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleChip(String label, bool value, Function(bool) onChanged) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: value ? AppTheme.primaryPurpleLight : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: value ? AppTheme.primaryPurple : AppTheme.borderColor,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: value ? AppTheme.primaryPurple : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: value ? AppTheme.primaryPurple : AppTheme.borderColor,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: value ? AppTheme.primaryPurple : AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
        ),
      ],
    );
  }

  Widget _buildClearSelectionButton() {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => _graphState.selectNode(null),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.sentimentNegativeBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.sentimentNegative.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.close, size: 12, color: AppTheme.sentimentNegative),
              const SizedBox(width: 4),
              Text(
                'Clear selection',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.sentimentNegative,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return Container(
      width: 220,
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, size: 16, color: AppTheme.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Search nodes...',
                hintStyle: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
              style: const TextStyle(fontSize: 12, color: AppTheme.textPrimary),
            ),
          ),
          if (_searchController.text.isNotEmpty)
            GestureDetector(
              onTap: () {
                _searchController.clear();
                _graphState.updateSearchQuery('');
              },
              child: const Icon(Icons.close, size: 14, color: AppTheme.textSecondary),
            ),
        ],
      ),
    );
  }
}
