import 'dart:math';

import 'package:flutter/material.dart';
import '../models/models.dart';

/// Encapsulates the force-directed simulation, filtering, and selection state
/// for the Journalist Intelligence Graph.
///
/// Notifies listeners on filter/selection changes so the UI can rebuild.
/// Physics ticks are decoupled via [frame] so the canvas repaints without
/// rebuilding the widget tree.
class GraphState extends ChangeNotifier {
  // -------------------------------------------------------------------------
  // Canvas & physics constants
  // -------------------------------------------------------------------------
  static double canvasWidth = 1600;
  static double canvasHeight = 1000;
  static Offset get canvasCenter =>
      Offset(canvasWidth / 2, canvasHeight / 2);

  /// Call this when the screen size changes (e.g. on resize or orientation change).
  static void setCanvasSize(double width, double height) {
    canvasWidth = width;
    canvasHeight = height;
  }

  // Gentle repulsion: just enough to prevent overlap
  static const double kRepel = 150.0;
  static const double minRepelDist = 15.0;
  static const double maxRepelDist = 150.0;

  // Gentle springs: keep connections visible but not tight
  static const double kSpringJournalistArticle = 0.06;
  static const double restLengthJournalistArticle = 55.0;

  static const double kSpringArticleEntity = 0.04;
  static const double restLengthArticleEntity = 45.0;

  // Anchor: very gentle pull toward ring position
  static const double kAnchor = 0.04;

  // Centroid: very gentle pull for shared entities
  static const double kCentroid = 0.02;

  // Center gravity: almost zero
  static const double kCenterGravity = 0.0005;

  // High damping + low cap = settles quickly, minimal drift
  static const double damping = 0.97;
  static const double maxVelocity = 4.0;

  // -------------------------------------------------------------------------
  // Mutable collections
  // -------------------------------------------------------------------------
  final List<GraphNodeModel> nodes = [];
  final List<GraphEdgeModel> edges = [];

  // Maps for O(1) lookups during physics and rendering
  final Map<String, GraphNodeModel> _nodeMap = {};
  final Map<String, List<String>> _adjacency = {};

  // -------------------------------------------------------------------------
  // Filters & selection
  // -------------------------------------------------------------------------
  bool showJournalists = true;
  bool showArticles = true;
  bool showEntities = true;
  String selectedTopic = 'All';
  String selectedTimeRange = 'All Time';
  String? selectedNodeId;
  String searchQuery = '';

  // Pre-computed per-frame opacity maps (derived from filters + selection)
  final Map<String, double> nodeOpacities = {};
  final Map<String, double> edgeOpacities = {};

  // -------------------------------------------------------------------------
  // Paint-only notifier (physics ticks bump this without rebuilding UI)
  // -------------------------------------------------------------------------
  final ValueNotifier<int> frame = ValueNotifier(0);

  // -------------------------------------------------------------------------
  // Construction & graph building
  // -------------------------------------------------------------------------
  GraphState() {
    _buildGraphFromAppData();
    _precomputeAdjacency();
    _initAnchorPositions();
    final tickCount = min(60, max(20, nodes.length ~/ 50));
    _warmUpSimulation(ticks: tickCount);
    _recalculateOpacities();
  }

  /// Rebuilds the entire graph from [AppData].
  /// Call this when the backend data has been refreshed.
  void rebuildFromAppData() {
    nodes.clear();
    edges.clear();
    _nodeMap.clear();
    _edgeKeys.clear();
    _adjacency.clear();

    // Reset filters to default so the rebuilt graph starts clean
    showJournalists = true;
    showArticles = true;
    showEntities = true;
    selectedTopic = 'All';
    selectedTimeRange = 'All Time';
    selectedNodeId = null;
    searchQuery = '';

    _buildGraphFromAppData();
    _precomputeAdjacency();
    _initAnchorPositions();
    final tickCount = min(60, max(20, nodes.length ~/ 50));
    _warmUpSimulation(ticks: tickCount);
    _recalculateOpacities();
    notifyListeners();
  }

  /// Rebuilds the graph from [AppData] static collections.
  /// Uses a sorted, clustered layout to keep connections short and readable.
  void _buildGraphFromAppData() {
    nodes.clear();
    edges.clear();
    _nodeMap.clear();
    _edgeKeys.clear();

    // --- Journalists: sorted by article count, placed on outer ring ---
    final journalistCount = AppData.journalists.length;
    const outerRadius = 260.0;
    final angleStep = (2 * pi) / (journalistCount == 0 ? 1 : journalistCount);

    // Sort so journalists with more articles get defined positions
    final sortedJournalists = [...AppData.journalists]
      ..sort((a, b) => b.articleCount.compareTo(a.articleCount));

    // Map from original journalist index to sorted position
    final journalistAngleMap = <String, double>{};

    for (int i = 0; i < journalistCount; i++) {
      final j = sortedJournalists[i];
      final angle = i * angleStep;
      journalistAngleMap[j.id] = angle;
      final anchor = canvasCenter +
          Offset(cos(angle) * outerRadius, sin(angle) * outerRadius);

      final node = GraphNodeModel(
        id: 'j_${j.id}',
        domainId: j.id,
        label: j.initial,
        type: NodeType.journalist,
        position: anchor,
        velocity: Offset.zero,
        mass: 6.0,
        radius: 24,
        topics: j.topics,
        anchor: anchor,
      );
      _addNode(node);
    }

    // --- Articles: grouped in arcs around their primary journalist ---
    final articlesWithJournalistEdge = <String>{};
    final articlesByJournalist = <String, List<Article>>{};
    final orphanArticles = <Article>[];

    for (final a in AppData.articles) {
      final primaryAuthor = a.authors.isNotEmpty ? a.authors.first : null;
      final jId = primaryAuthor?.id ?? a.authorId;
      if (jId != 'Unknown' && journalistAngleMap.containsKey(jId)) {
        articlesByJournalist.putIfAbsent(jId, () => []).add(a);
      } else {
        orphanArticles.add(a);
      }
    }

    // Place articles in sorted arcs around each journalist
    for (final entry in articlesByJournalist.entries) {
      final jId = entry.key;
      final articles = entry.value;
      final jAngle = journalistAngleMap[jId]!;
      final jNode = _nodeMap['j_$jId'];
      if (jNode == null) continue;

      // Sort by date so arc has some order
      articles.sort((a, b) => a.date.compareTo(b.date));

      // Each journalist gets a sector of the circle
      final sectorWidth = angleStep * 0.75;
      const articleRadius = 100.0;

      for (int ai = 0; ai < articles.length; ai++) {
        final a = articles[ai];
        final angleOffset =
            (ai + 0.5) * (sectorWidth / (articles.length + 1)) - sectorWidth / 2;
        final articleAngle = jAngle + angleOffset;
        final startPos = jNode.position +
            Offset(cos(articleAngle) * articleRadius, sin(articleAngle) * articleRadius);

        _addArticleNode(a, startPos, articlesWithJournalistEdge);
      }
    }

    // Orphan articles: place near center in a small spiral
    for (int i = 0; i < orphanArticles.length; i++) {
      final a = orphanArticles[i];
      final angle = i * 1.2;
      const radius = 50.0;
      final startPos = canvasCenter +
          Offset(cos(angle) * radius, sin(angle) * radius);
      _addArticleNode(a, startPos, articlesWithJournalistEdge);
    }

    // --- Entities: at centroid of connected articles, with small offset ---
    for (int i = 0; i < AppData.entities.length; i++) {
      final e = AppData.entities[i];
      final connectedArticles = e.articleIds.map((id) => 'a_$id').toList();
      if (connectedArticles.isEmpty) continue;

      // Compute centroid of connected articles
      Offset startPos = canvasCenter;
      double sx = 0, sy = 0;
      int count = 0;
      for (final id in connectedArticles) {
        final n = _nodeMap[id];
        if (n != null) {
          sx += n.position.dx;
          sy += n.position.dy;
          count++;
        }
      }
      if (count > 0) {
        startPos = Offset(sx / count, sy / count);
      }

      // Add a small deterministic offset so overlapping entities separate
      final offsetAngle = (i % 7) * 0.9;
      const offsetDist = 28.0;
      startPos += Offset(cos(offsetAngle) * offsetDist, sin(offsetAngle) * offsetDist);

      final node = GraphNodeModel(
        id: 'e_${e.id}',
        domainId: e.id,
        label: e.name[0].toUpperCase(),
        type: NodeType.entity,
        position: startPos,
        velocity: Offset.zero,
        mass: 1.5,
        radius: 14,
        connectedArticleIds: connectedArticles,
        entityType: e.type,
        topics: e.topics,
      );
      _addNode(node);

      for (final articleId in connectedArticles) {
        _addEdge(GraphEdgeModel(
          sourceId: articleId,
          targetId: 'e_${e.id}',
          sentiment: -1,
        ));
      }
    }
  }

  void _addArticleNode(Article a, Offset startPos, Set<String> articlesWithJournalistEdge) {
    // Build edges for ALL authors returned by the backend.
    final authorNodeIds = <String>{};
    for (final author in a.authors) {
      String? nodeId;
      final byId = _nodeMap['j_${author.id}'];
      if (byId != null && byId.isJournalist) {
        nodeId = byId.id;
      } else {
        final byName = AppData.journalistMap.values.firstWhere(
          (j) => j.name.toLowerCase() == author.name.toLowerCase(),
          orElse: () => Journalist(id: '', name: '', articleCount: 0, avgSentiment: 0, topics: []),
        );
        if (byName.id.isNotEmpty) {
          nodeId = 'j_${byName.id}';
        }
      }
      if (nodeId != null) {
        authorNodeIds.add(nodeId);
      }
    }

    final primaryAuthorNodeId = authorNodeIds.isNotEmpty ? authorNodeIds.first : null;

    final node = GraphNodeModel(
      id: 'a_${a.id}',
      domainId: a.id,
      label: '',
      type: NodeType.article,
      position: startPos,
      velocity: Offset.zero,
      mass: 2.5,
      radius: 16,
      parentId: primaryAuthorNodeId,
      sentiment: a.sentiment,
      topics: [a.topic],
    );
    _addNode(node);

    // Create one edge per unique journalist->article relationship.
    for (final journalistNodeId in authorNodeIds) {
      final edgeKey = '$journalistNodeId::a_${a.id}';
      if (!articlesWithJournalistEdge.contains(edgeKey)) {
        articlesWithJournalistEdge.add(edgeKey);
        final author = a.authors.firstWhere(
          (auth) => 'j_${auth.id}' == journalistNodeId,
          orElse: () => ArticleAuthor(id: '', name: '', sentiment: a.sentiment),
        );
        _addEdge(GraphEdgeModel(
          sourceId: journalistNodeId,
          targetId: 'a_${a.id}',
          sentiment: author.sentiment,
        ));
      }
    }
  }

  void _addNode(GraphNodeModel node) {
    if (_nodeMap.containsKey(node.id)) return; // skip duplicates
    nodes.add(node);
    _nodeMap[node.id] = node;
  }

  final Set<String> _edgeKeys = {};

  void _addEdge(GraphEdgeModel edge) {
    final key = '${edge.sourceId}::${edge.targetId}';
    if (_edgeKeys.contains(key)) return; // skip duplicate edges
    _edgeKeys.add(key);
    edges.add(edge);
  }

  void _precomputeAdjacency() {
    _adjacency.clear();
    for (final edge in edges) {
      _adjacency.putIfAbsent(edge.sourceId, () => []).add(edge.targetId);
      _adjacency.putIfAbsent(edge.targetId, () => []).add(edge.sourceId);
    }
  }

  void _initAnchorPositions() {
    for (final node in nodes) {
      if (node.isJournalist && node.anchor == Offset.zero) {
        node.anchor = node.position;
      }
    }
  }

  // -------------------------------------------------------------------------
  // Physics tick
  // -------------------------------------------------------------------------

  /// Advances the simulation by one step.
  /// Bumps [frame] so the canvas repaints without rebuilding the UI.
  void tick() {
    _applyRepulsion();
    _applySpringAttraction();
    _applyAnchorForces();
    _applyCentroidForces();
    _applyCenterGravity();
    _updatePositions();
    frame.value++;
  }

  /// Runs a batch of ticks synchronously for initial warm-up.
  void _warmUpSimulation({required int ticks}) {
    for (int i = 0; i < ticks; i++) {
      _applyRepulsion();
      _applySpringAttraction();
      _applyAnchorForces();
      _applyCentroidForces();
      _applyCenterGravity();
      _updatePositions();
    }
    frame.value++;
  }

  /// Returns true when a node is allowed to participate in the physics
  /// simulation based on the type visibility toggles.
  bool _isVisibleByTypeFilter(GraphNodeModel node) {
    if (node.isJournalist && !showJournalists) return false;
    if (node.isArticle && !showArticles) return false;
    if (node.isEntity && !showEntities) return false;
    return true;
  }

  // -------------------------------------------------------------------------
  // Spatial Grid for O(n) repulsion
  // -------------------------------------------------------------------------
  void _applyRepulsion() {
    const cellSize = maxRepelDist;
    final grid = <String, List<GraphNodeModel>>{};

    // 1. Populate grid
    for (final node in nodes) {
      if (!_isVisibleByTypeFilter(node)) continue;
      final cx = (node.position.dx / cellSize).floor();
      final cy = (node.position.dy / cellSize).floor();
      final key = '${cx}_$cy';
      grid.putIfAbsent(key, () => []).add(node);
    }

    // 2. Compute repulsion only against nodes in same/neighboring cells
    for (final a in nodes) {
      if (!_isVisibleByTypeFilter(a)) continue;
      final cx = (a.position.dx / cellSize).floor();
      final cy = (a.position.dy / cellSize).floor();

      for (int dx = -1; dx <= 1; dx++) {
        for (int dy = -1; dy <= 1; dy++) {
          final key = '${cx + dx}_${cy + dy}';
          final cell = grid[key];
          if (cell == null) continue;

          for (final b in cell) {
            if (b == a) continue;
            if (!_isVisibleByTypeFilter(b)) continue;
            if (b.id.compareTo(a.id) <= 0) continue;

            final diff = a.position - b.position;
            double dist = diff.distance;
            if (dist < 1.0) dist = 1.0;
            if (dist > maxRepelDist) continue;

            final effectiveDist = dist < minRepelDist ? minRepelDist : dist;
            final force = kRepel * a.mass * b.mass / (effectiveDist * effectiveDist);
            final dir = diff / dist;

            a.velocity += dir * force;
            b.velocity -= dir * force;
          }
        }
      }
    }
  }

  void _applySpringAttraction() {
    for (final edge in edges) {
      final source = _nodeMap[edge.sourceId];
      final target = _nodeMap[edge.targetId];
      if (source == null || target == null) continue;
      if (!_isVisibleByTypeFilter(source) || !_isVisibleByTypeFilter(target)) {
        continue;
      }

      final diff = target.position - source.position;
      double dist = diff.distance;
      if (dist < 1.0) dist = 1.0;

      final bool isJournalistArticle = source.isJournalist && target.isArticle;
      final double kSpring = isJournalistArticle
          ? kSpringJournalistArticle
          : kSpringArticleEntity;
      final double restLength = isJournalistArticle
          ? restLengthJournalistArticle
          : restLengthArticleEntity;

      final displacement = dist - restLength;
      final force = kSpring * displacement;
      final dir = diff / dist;

      source.velocity += dir * force;
      target.velocity -= dir * force;
    }
  }

  void _applyAnchorForces() {
    for (final node in nodes) {
      if (!node.isJournalist) continue;
      if (!_isVisibleByTypeFilter(node)) continue;
      final diff = node.anchor - node.position;
      node.velocity += diff * kAnchor;
    }
  }

  void _applyCentroidForces() {
    for (final node in nodes) {
      if (!node.isSharedEntity) continue;
      if (!_isVisibleByTypeFilter(node)) continue;
      final centroid = _computeCentroid(node.connectedArticleIds);
      if (centroid == null) continue;
      final diff = centroid - node.position;
      node.velocity += diff * kCentroid;
    }
  }

  void _applyCenterGravity() {
    for (final node in nodes) {
      if (!_isVisibleByTypeFilter(node)) continue;
      final diff = canvasCenter - node.position;
      node.velocity += diff * kCenterGravity;
    }
  }

  void _updatePositions() {
    for (final node in nodes) {
      node.velocity *= damping;

      if (node.velocity.distance > maxVelocity) {
        node.velocity = node.velocity / node.velocity.distance * maxVelocity;
      }

      node.position += node.velocity;

      const margin = 60.0;
      if (node.position.dx < margin) {
        node.position = Offset(margin, node.position.dy);
        node.velocity = Offset(node.velocity.dx.abs(), node.velocity.dy);
      }
      if (node.position.dx > canvasWidth - margin) {
        node.position = Offset(canvasWidth - margin, node.position.dy);
        node.velocity = Offset(-node.velocity.dx.abs(), node.velocity.dy);
      }
      if (node.position.dy < margin) {
        node.position = Offset(node.position.dx, margin);
        node.velocity = Offset(node.velocity.dx, node.velocity.dy.abs());
      }
      if (node.position.dy > canvasHeight - margin) {
        node.position = Offset(node.position.dx, canvasHeight - margin);
        node.velocity = Offset(node.velocity.dx, -node.velocity.dy.abs());
      }
    }
  }

  Offset? _computeCentroid(List<String> articleIds) {
    if (articleIds.isEmpty) return null;
    double sx = 0, sy = 0;
    int count = 0;
    for (final id in articleIds) {
      final n = _nodeMap[id];
      if (n != null) {
        sx += n.position.dx;
        sy += n.position.dy;
        count++;
      }
    }
    if (count == 0) return null;
    return Offset(sx / count, sy / count);
  }

  // -------------------------------------------------------------------------
  // Filtering & selection API
  // -------------------------------------------------------------------------

  void updateFilters({
    bool? showJournalists,
    bool? showArticles,
    bool? showEntities,
    String? selectedTopic,
  }) {
    if (showJournalists != null) this.showJournalists = showJournalists;
    if (showArticles != null) this.showArticles = showArticles;
    if (showEntities != null) this.showEntities = showEntities;
    if (selectedTopic != null) this.selectedTopic = selectedTopic;
    _recalculateOpacities();
    notifyListeners();
  }

  void updateSearchQuery(String query) {
    searchQuery = query.trim();
    _recalculateOpacities();
    notifyListeners();
  }

  void updateTimeRange(String range) {
    selectedTimeRange = range;
    _recalculateOpacities();
    notifyListeners();
  }

  void selectNode(String? nodeId) {
    selectedNodeId = nodeId;
    _recalculateOpacities();
    notifyListeners();
  }

  /// Returns the set of 1st-degree neighbor ids for a given node.
  Set<String> getNeighbors(String nodeId) {
    final neighbors = _adjacency[nodeId];
    if (neighbors == null) return {};
    return neighbors.toSet();
  }

  /// Computes opacity values for every node and edge based on the current
  /// [show*] toggles, [selectedTopic], [searchQuery], and [selectedNodeId].
  void _recalculateOpacities() {
    nodeOpacities.clear();
    edgeOpacities.clear();

    final highlightSet = <String>{};
    if (selectedNodeId != null) {
      highlightSet.add(selectedNodeId!);
      highlightSet.addAll(getNeighbors(selectedNodeId!));
    }

    for (final node in nodes) {
      nodeOpacities[node.id] = _computeNodeOpacity(node, highlightSet);
    }

    for (final edge in edges) {
      edgeOpacities[_edgeKey(edge)] = _computeEdgeOpacity(edge, highlightSet);
    }
  }

  double _computeNodeOpacity(GraphNodeModel node, Set<String> highlightSet) {
    // 1. Type toggle filter -- fully hide removed node types
    if (node.isJournalist && !showJournalists) return 0.0;
    if (node.isArticle && !showArticles) return 0.0;
    if (node.isEntity && !showEntities) return 0.0;

    // 2. Selection highlight overrides everything else
    if (selectedNodeId != null) {
      if (highlightSet.contains(node.id)) return 1.0;
      return 0.2;
    }

    // 3. Search dimming -- dim non-matches to 10% so the web stays intact
    if (searchQuery.isNotEmpty) {
      if (_nodeMatchesSearch(node)) return 1.0;
      return 0.1;
    }

    // 4. Time range dimming
    if (selectedTimeRange != 'All Time') {
      if (!_nodeMatchesTimeRange(node)) return 0.1;
    }

    // 5. Topic dimming
    if (selectedTopic != 'All') {
      if (_nodeMatchesTopic(node)) return 1.0;
      return 0.1;
    }

    return 1.0;
  }

  double _computeEdgeOpacity(GraphEdgeModel edge, Set<String> highlightSet) {
    final source = _nodeMap[edge.sourceId];
    final target = _nodeMap[edge.targetId];
    if (source == null || target == null) return 0.0;

    // Type toggle filter: hide edges connected to hidden node types
    if (nodeOpacities[source.id] == 0.0 || nodeOpacities[target.id] == 0.0) {
      return 0.0;
    }

    // Selection highlight
    if (selectedNodeId != null) {
      final inHighlight = highlightSet.contains(edge.sourceId) &&
          highlightSet.contains(edge.targetId);
      if (inHighlight) return 1.0;
      return 0.05;
    }

    // Always inherit the visual opacity of both endpoints so dimmed nodes
    // keep their structural edges visible (just faded).
    return (nodeOpacities[source.id]!).clamp(0.0, 1.0) *
        (nodeOpacities[target.id]!).clamp(0.0, 1.0);
  }

  // -------------------------------------------------------------------------
  // Search / filter matching (optimized with O(1) AppData maps)
  // -------------------------------------------------------------------------
  bool _nodeMatchesSearch(GraphNodeModel node) {
    final q = searchQuery.toLowerCase();
    if (node.label.toLowerCase().contains(q)) return true;

    if (node.isJournalist) {
      final j = AppData.journalistMap[node.domainId];
      if (j != null) {
        if (j.name.toLowerCase().contains(q)) return true;
        if (j.topics.any((t) => t.toLowerCase().contains(q))) return true;
      }
    } else if (node.isArticle) {
      final a = AppData.articleMap[node.domainId];
      if (a != null) {
        if (a.title.toLowerCase().contains(q)) return true;
        if (a.authors.any((auth) => auth.name.toLowerCase().contains(q))) return true;
        if (a.topic.toLowerCase().contains(q)) return true;
      }
    } else if (node.isEntity) {
      final e = AppData.entityMap[node.domainId];
      if (e != null) {
        if (e.name.toLowerCase().contains(q)) return true;
        if (e.type.toLowerCase().contains(q)) return true;
      }
    }
    return false;
  }

  bool _nodeMatchesTopic(GraphNodeModel node) {
    if (node.topics.contains(selectedTopic)) return true;
    if (node.isJournalist) {
      final articles = AppData.articlesByAuthor[node.domainId];
      if (articles != null) return articles.any((a) => a.topic == selectedTopic);
    }
    if (node.isEntity) {
      final articles = AppData.articlesByEntity[node.label];
      if (articles != null) return articles.any((a) => a.topic == selectedTopic);
    }
    return false;
  }

  bool _nodeMatchesTimeRange(GraphNodeModel node) {
    if (node.isArticle) {
      final a = AppData.articleMap[node.domainId];
      if (a == null) return true;
      return _dateInRange(a.date);
    }
    if (node.isJournalist) {
      final articles = AppData.articlesByAuthor[node.domainId];
      if (articles == null) return true;
      return articles.any((a) => _dateInRange(a.date));
    }
    if (node.isEntity) {
      final articles = AppData.articlesByEntity[node.label];
      if (articles == null) return true;
      return articles.any((a) => _dateInRange(a.date));
    }
    return true;
  }

  bool _dateInRange(DateTime date) {
    final now = DateTime.now();
    switch (selectedTimeRange) {
      case 'Last Month':
        return date.isAfter(now.subtract(const Duration(days: 30)));
      case 'Last 3 Months':
        return date.isAfter(now.subtract(const Duration(days: 90)));
      case 'Last Year':
        return date.isAfter(now.subtract(const Duration(days: 365)));
      default:
        return true;
    }
  }

  String _edgeKey(GraphEdgeModel edge) => '${edge.sourceId}::${edge.targetId}';

  // -------------------------------------------------------------------------
  // Helpers for UI
  // -------------------------------------------------------------------------

  double getNodeOpacity(String nodeId) => nodeOpacities[nodeId] ?? 1.0;

  double getEdgeOpacity(GraphEdgeModel edge) =>
      edgeOpacities[_edgeKey(edge)] ?? 1.0;

  GraphNodeModel? getNode(String id) => _nodeMap[id];

  @override
  void dispose() {
    frame.dispose();
    super.dispose();
  }
}
