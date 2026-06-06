import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/detail_dialogs.dart';
import '../widgets/shared_widgets.dart';

class EntitiesPage extends StatefulWidget {
  final Function(String) onEntityTap;
  final String? preselectedName;

  const EntitiesPage({
    super.key,
    required this.onEntityTap,
    this.preselectedName,
  });

  @override
  State<EntitiesPage> createState() => _EntitiesPageState();
}

class _EntitiesPageState extends State<EntitiesPage> {
  String _filter = 'all';
  String _sortBy = 'name_asc';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.preselectedName != null) {
        Entity? entity;
        try {
          entity = AppData.entities.firstWhere(
            (e) => e.name == widget.preselectedName,
          );
        } catch (_) {
          entity = null;
        }
        if (entity != null) {
          DetailDialogs.showEntityDetail(context, entity);
        }
      }
    });
  }

  List<Entity> get _filteredEntities {
    var list = AppData.entities.where((e) {
      final matchesSearch = e.name.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesFilter = _filter == 'all' || e.type.toLowerCase() == _filter.toLowerCase();
      return matchesSearch && matchesFilter;
    }).toList();

    switch (_sortBy) {
      case 'name_asc':
        list.sort((a, b) => a.name.compareTo(b.name));
        break;
      case 'name_desc':
        list.sort((a, b) => b.name.compareTo(a.name));
        break;
      case 'mentions_desc':
        list.sort((a, b) => b.mentions.compareTo(a.mentions));
        break;
      case 'mentions_asc':
        list.sort((a, b) => a.mentions.compareTo(b.mentions));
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
            const Text(
              'Entities',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'People, organizations, and locations mentioned in articles',
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 16),

            // Filter chips + search row
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip('All', 'all'),
                  const SizedBox(width: 8),
                  _buildFilterChip('Location', 'location'),
                  const SizedBox(width: 8),
                  _buildFilterChip('Organization', 'organization'),
                  const SizedBox(width: 8),
                  _buildFilterChip('Person', 'person'),
                  const SizedBox(width: 16),
                  _buildSortChip('Name A-Z', 'name_asc'),
                  const SizedBox(width: 8),
                  _buildSortChip('Name Z-A', 'name_desc'),
                  const SizedBox(width: 8),
                  _buildSortChip('Mentions High-Low', 'mentions_desc'),
                  const SizedBox(width: 8),
                  _buildSortChip('Mentions Low-High', 'mentions_asc'),
                  const SizedBox(width: 16),
                  CompactSearchBar(
                    hintText: 'Search entities...',
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Entity list
            Expanded(
              child: ListView.builder(
                itemCount: _filteredEntities.length,
                itemBuilder: (context, index) {
                  final entity = _filteredEntities[index];
                  return _buildEntityRow(entity);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _filter == value;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _filter = value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primaryPurple : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? AppTheme.primaryPurple : AppTheme.borderColor,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: isSelected ? Colors.white : AppTheme.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSortChip(String label, String value) {
    final isSelected = _sortBy == value;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _sortBy = value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primaryPurpleLight : AppTheme.tagBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? AppTheme.primaryPurple : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: isSelected ? AppTheme.primaryPurple : AppTheme.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEntityRow(Entity entity) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          DetailDialogs.showEntityDetail(context, entity);
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.cardBackground,
            borderRadius: BorderRadius.circular(AppTheme.cardRadius),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.entityTypeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  entity.icon,
                  size: 20,
                  color: AppTheme.entityTypeColor,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entity.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entity.type,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.entityTypeColor,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.primaryPurpleLight,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${entity.mentions} mentions',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.primaryPurple,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
