import 'dart:async';

import 'package:flutter/material.dart';
import 'package:journalist_intelligence_graph/theme.dart';
import 'package:journalist_intelligence_graph/widgets/sidebar.dart';
import 'services/data_service.dart';
import 'pages/journalists_page.dart';
import 'pages/articles_page.dart';
import 'pages/entities_page.dart';
import 'pages/topics_page.dart';
import 'pages/load_data_page.dart';
import 'pages/platform_feedback_page.dart';
import 'pages/graph_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentPage = 1; // Default to Journalist Profiles
  String? _selectedJournalistId;
  String? _selectedTopicName;
  String? _selectedEntityName;
  bool _isLoading = true;
  bool _loadError = false;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
    // Auto-refresh every 30 seconds to keep data in sync with backend
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (mounted && _currentPage != 0) {
        // Don't auto-refresh while on the LoadData page
        _loadData(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    final success = await DataService.loadAllData();
    if (mounted) {
      setState(() {
        _isLoading = false;
        _loadError = !success;
      });
      if (!success && !silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not connect to backend. Showing fallback data. '
              'Make sure the FastAPI server is running on localhost:8000.',
            ),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 6),
          ),
        );
      }
    }
  }

  void _setPage(int index) {
    setState(() {
      _currentPage = index;
      _selectedJournalistId = null;
      _selectedTopicName = null;
      _selectedEntityName = null;
    });
  }

  void _navigateToJournalist(String journalistId) {
    setState(() {
      _currentPage = 1;
      _selectedJournalistId = journalistId;
    });
  }

  void _navigateToTopic(String topicName) {
    setState(() {
      _currentPage = 4;
      _selectedTopicName = topicName;
    });
  }

  void _navigateToEntity(String entityName) {
    setState(() {
      _currentPage = 3;
      _selectedEntityName = entityName;
    });
  }

  NavItem _indexToNavItem(int index) {
    switch (index) {
      case 0: return NavItem.loadData;
      case 1: return NavItem.journalists;
      case 2: return NavItem.articles;
      case 3: return NavItem.entities;
      case 4: return NavItem.topics;
      case 5: return NavItem.graph;
      case 6: return NavItem.feedback;
      default: return NavItem.journalists;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 800;

    return Scaffold(
      drawer: !isDesktop && !_isLoading
          ? Drawer(
              child: Sidebar(
                selectedItem: _indexToNavItem(_currentPage),
                onItemSelected: (item) {
                  _setPage(_navItemToIndex(item));
                  Navigator.pop(context);
                },
                onTitleTap: () {
                  _setPage(1);
                  Navigator.pop(context);
                },
              ),
            )
          : null,
      appBar: !isDesktop && !_isLoading
          ? AppBar(
              title: const Text(
                'Journalist Intelligence Graph',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              backgroundColor: AppTheme.backgroundCanvas,
              elevation: 0,
              centerTitle: true,
            )
          : null,
      body: Row(
        children: [
          if (!_isLoading && isDesktop)
            Sidebar(
              selectedItem: _indexToNavItem(_currentPage),
              onItemSelected: (item) => _setPage(_navItemToIndex(item)),
              onTitleTap: () => _setPage(1),
            ),
          if (!_isLoading && isDesktop)
            const VerticalDivider(width: 1, color: AppTheme.borderColor),
          Expanded(
            child: _isLoading
                ? _buildLoadingScreen()
                : IndexedStack(
                    index: _currentPage,
                    children: [
                      LoadDataPage(
                        onImportSuccess: () => _loadData(),
                      ),
                      JournalistsPage(
                        onJournalistTap: (id) => _navigateToJournalist(id),
                        preselectedId: _selectedJournalistId,
                      ),
                      ArticlesPage(
                        onAuthorTap: (id) => _navigateToJournalist(id),
                        onTopicTap: (name) => _navigateToTopic(name),
                        onEntityTap: (name) => _navigateToEntity(name),
                      ),
                      EntitiesPage(
                        onEntityTap: (name) => _navigateToEntity(name),
                        preselectedName: _selectedEntityName,
                      ),
                      TopicsPage(
                        onTopicTap: (name) => _navigateToTopic(name),
                        preselectedName: _selectedTopicName,
                      ),
                      GraphPage(
                        onJournalistTap: (id) => _navigateToJournalist(id),
                        onTopicTap: (name) => _navigateToTopic(name),
                        onEntityTap: (name) => _navigateToEntity(name),
                      ),
                      const PlatformFeedbackPage(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingScreen() {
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
              'Loading graph data from backend...',
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  int _navItemToIndex(NavItem item) {
    switch (item) {
      case NavItem.loadData: return 0;
      case NavItem.journalists: return 1;
      case NavItem.articles: return 2;
      case NavItem.entities: return 3;
      case NavItem.topics: return 4;
      case NavItem.graph: return 5;
      case NavItem.feedback: return 6;
    }
  }
}
