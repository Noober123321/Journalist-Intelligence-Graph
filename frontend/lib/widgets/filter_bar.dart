import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme.dart';

/// Top control bar providing topic filtering, time range selection and search.
class FilterBar extends StatelessWidget {
  final bool showJournalists;
  final bool showArticles;
  final bool showEntities;
  final String selectedTopic;
  final String selectedTimeRange;
  final TextEditingController searchController;
  final ValueChanged<bool> onToggleJournalists;
  final ValueChanged<bool> onToggleArticles;
  final ValueChanged<bool> onToggleEntities;
  final ValueChanged<String> onTopicChanged;
  final ValueChanged<String> onTimeRangeChanged;
  final VoidCallback? onClearSelection;

  const FilterBar({
    super.key,
    required this.showJournalists,
    required this.showArticles,
    required this.showEntities,
    required this.selectedTopic,
    required this.selectedTimeRange,
    required this.searchController,
    required this.onToggleJournalists,
    required this.onToggleArticles,
    required this.onToggleEntities,
    required this.onTopicChanged,
    required this.onTimeRangeChanged,
    this.onClearSelection,
  });

  static const List<String> timeRanges = [
    'All Time',
    'Last Month',
    'Last 3 Months',
    'Last Year',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.borderColor)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Type toggles
          _buildToggleChip('Journalists', showJournalists, onToggleJournalists),
          const SizedBox(width: 6),
          _buildToggleChip('Articles', showArticles, onToggleArticles),
          const SizedBox(width: 6),
          _buildToggleChip('Entities', showEntities, onToggleEntities),
          const VerticalDivider(width: 24, indent: 6, endIndent: 6),

          // Topic dropdown
          _buildDropdown(
            value: selectedTopic,
            items: ['All', ...AppData.topics.map((t) => t.name)],
            onChanged: onTopicChanged,
            icon: Icons.topic_outlined,
          ),
          const SizedBox(width: 12),

          // Time range dropdown
          _buildDropdown(
            value: selectedTimeRange,
            items: timeRanges,
            onChanged: onTimeRangeChanged,
            icon: Icons.calendar_today_outlined,
          ),
          const SizedBox(width: 12),

          // Search
          Expanded(
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: AppTheme.backgroundCanvas,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(Icons.search, size: 16, color: AppTheme.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: searchController,
                      textAlignVertical: TextAlignVertical.center,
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
                ],
              ),
            ),
          ),

          if (onClearSelection != null) ...[
            const SizedBox(width: 10),
            _buildClearButton(),
          ],
        ],
      ),
    );
  }

  Widget _buildToggleChip(String label, bool value, ValueChanged<bool> onChanged) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: value ? AppTheme.primaryPurpleLight : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: value ? AppTheme.primaryPurple : AppTheme.borderColor,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: value ? AppTheme.primaryPurple : Colors.transparent,
                  borderRadius: BorderRadius.circular(3.5),
                  border: Border.all(
                    color: value ? AppTheme.primaryPurple : AppTheme.borderColor,
                    width: 1.5,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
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

  Widget _buildDropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String> onChanged,
    required IconData icon,
  }) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppTheme.backgroundCanvas,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          icon: const Icon(Icons.arrow_drop_down, size: 16, color: AppTheme.textSecondary),
          isDense: true,
          items: items.map((t) => DropdownMenuItem(
            value: t,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 13, color: AppTheme.textSecondary),
                const SizedBox(width: 6),
                Text(t, style: const TextStyle(fontSize: 12, color: AppTheme.textPrimary)),
              ],
            ),
          )).toList(),
          onChanged: (v) { if (v != null) onChanged(v); },
        ),
      ),
    );
  }

  Widget _buildClearButton() {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onClearSelection,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: AppTheme.sentimentNegativeBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.sentimentNegative.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.close, size: 12, color: AppTheme.sentimentNegative),
              const SizedBox(width: 4),
              Text(
                'Clear',
                style: TextStyle(
                  fontSize: 11,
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
}
