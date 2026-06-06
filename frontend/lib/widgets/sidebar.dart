import 'package:flutter/material.dart';
import '../theme.dart';

enum NavItem {
  loadData,
  journalists,
  articles,
  entities,
  topics,
  graph,
  feedback,
}

class Sidebar extends StatelessWidget {
  final NavItem selectedItem;
  final Function(NavItem) onItemSelected;
  final VoidCallback onTitleTap;

  const Sidebar({
    super.key,
    required this.selectedItem,
    required this.onItemSelected,
    required this.onTitleTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppTheme.sidebarWidth,
      decoration: const BoxDecoration(
        color: AppTheme.sidebarBackground,
        border: Border(
          right: BorderSide(color: AppTheme.borderColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Brand Title
          Padding(
            padding: const EdgeInsets.all(20),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: onTitleTap,
                child: Row(
                  children: [
                    const Icon(
                      Icons.auto_graph,
                      color: AppTheme.primaryPurple,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Journalist Intelligence Graph',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primaryPurple,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Divider(height: 1, color: AppTheme.dividerColor),
          const SizedBox(height: 16),

          // DATA Section
          _buildSectionLabel('DATA'),
          _buildNavItem(
            icon: Icons.download,
            label: 'Load Article Data',
            item: NavItem.loadData,
          ),

          const SizedBox(height: 16),

          // EXPLORE Section
          _buildSectionLabel('EXPLORE'),
          _buildNavItem(
            icon: Icons.people,
            label: 'Journalist Profiles',
            item: NavItem.journalists,
          ),
          _buildNavItem(
            icon: Icons.article,
            label: 'Articles',
            item: NavItem.articles,
          ),
          _buildNavItem(
            icon: Icons.label_outline,
            label: 'Entities',
            item: NavItem.entities,
          ),
          _buildNavItem(
            icon: Icons.tag,
            label: 'Topics',
            item: NavItem.topics,
          ),
          _buildNavItem(
            icon: Icons.account_tree,
            label: 'Graph',
            item: NavItem.graph,
          ),

          const Spacer(),
          const Divider(height: 1, color: AppTheme.dividerColor),
          const SizedBox(height: 16),

          // Platform Feedback at bottom
          _buildNavItem(
            icon: Icons.chat_bubble_outline,
            label: 'Platform Feedback',
            item: NavItem.feedback,
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: AppTheme.textSecondary,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required NavItem item,
  }) {
    final isSelected = selectedItem == item;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => onItemSelected(item),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.activeItemBg : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected ? AppTheme.primaryPurple : AppTheme.textMuted,
              ),
              const SizedBox(width: 10),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: isSelected ? AppTheme.primaryPurple : AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
