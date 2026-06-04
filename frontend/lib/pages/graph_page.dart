import 'dart:math';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme.dart';

class GraphPage extends StatefulWidget {
  const GraphPage({super.key});

  @override
  State<GraphPage> createState() => _GraphPageState();
}

class _GraphPageState extends State<GraphPage> {
  bool showJournalists = true;
  bool showArticles = true;
  bool showEntities = true;
  String selectedTopic = 'All';

  @override
  Widget build(BuildContext context) {
    final graphData = _buildGraphData();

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
            Row(
              children: [
                _buildToggleChip('Journalists', showJournalists, (v) => setState(() => showJournalists = v)),
                const SizedBox(width: 8),
                _buildToggleChip('Articles', showArticles, (v) => setState(() => showArticles = v)),
                const SizedBox(width: 8),
                _buildToggleChip('Entities', showEntities, (v) => setState(() => showEntities = v)),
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
                      value: selectedTopic,
                      items: ['All', ...AppData.topics.map((t) => t.name)]
                          .map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 13))))
                          .toList(),
                      onChanged: (v) => setState(() => selectedTopic = v!),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Legend
            Row(
              children: [
                _buildLegendItem(Colors.green, 'Sentiment >= 0.6'),
                const SizedBox(width: 16),
                _buildLegendItem(Colors.red, 'Sentiment <= 0.4'),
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
                child: InteractiveViewer(
                  boundaryMargin: const EdgeInsets.all(20),
                  minScale: 0.5,
                  maxScale: 3.0,
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: GraphPainter(graphData),
                  ),
                ),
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

  GraphData _buildGraphData() {
    final nodes = <GraphNode>[];
    final edges = <GraphEdge>[];
    final rng = Random(42);
    final usedPositions = <String>[];

    String posKey(double x, double y) => '${x.round()},${y.round()}';

    double nextX() => 100 + rng.nextDouble() * 600;
    double nextY() => 80 + rng.nextDouble() * 400;

    // Journalist nodes (purple circles)
    if (showJournalists) {
      for (final j in AppData.journalists) {
        double x = nextX();
        double y = nextY();
        while (usedPositions.contains(posKey(x, y))) {
          x = nextX();
          y = nextY();
        }
        usedPositions.add(posKey(x, y));
        nodes.add(GraphNode(
          id: 'j_${j.id}',
          label: j.initial,
          type: 'journalist',
          x: x,
          y: y,
        ));
      }
    }

    // Article nodes (blue squares)
    if (showArticles) {
      final filteredArticles = selectedTopic == 'All'
          ? AppData.articles
          : AppData.articles.where((a) => a.topic == selectedTopic).toList();

      for (final a in filteredArticles) {
        double x = nextX();
        double y = nextY();
        while (usedPositions.contains(posKey(x, y))) {
          x = nextX();
          y = nextY();
        }
        usedPositions.add(posKey(x, y));
        nodes.add(GraphNode(
          id: 'a_${a.id}',
          label: 'A',
          type: 'article',
          x: x,
          y: y,
        ));

        // Edge journalist -> article
        GraphNode? journalistNode;
        try {
          journalistNode = nodes.firstWhere((n) => n.id == 'j_${a.authorId}');
        } catch (_) {
          journalistNode = null;
        }
        if (journalistNode != null) {
          edges.add(GraphEdge(
            source: journalistNode.id,
            target: 'a_${a.id}',
            sentiment: a.sentiment,
          ));
        }
      }
    }

    // Entity nodes (orange)
    if (showEntities) {
      for (final e in AppData.entities) {
        double x = nextX();
        double y = nextY();
        while (usedPositions.contains(posKey(x, y))) {
          x = nextX();
          y = nextY();
        }
        usedPositions.add(posKey(x, y));
        nodes.add(GraphNode(
          id: 'e_${e.id}',
          label: e.name.substring(0, min(2, e.name.length)),
          type: 'entity',
          x: x,
          y: y,
        ));

        // Find articles mentioning this entity
        for (final a in AppData.articles) {
          if (a.mentionedEntities.any((me) => me.name == e.name)) {
            edges.add(GraphEdge(
              source: 'a_${a.id}',
              target: 'e_${e.id}',
              sentiment: -1, // entity links are neutral/gray
            ));
          }
        }
      }
    }

    return GraphData(nodes: nodes, edges: edges);
  }
}

class GraphPainter extends CustomPainter {
  final GraphData data;

  GraphPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    final nodePositions = <String, Offset>{};

    // Draw edges first
    for (final edge in data.edges) {
      GraphNode? source;
      GraphNode? target;
      try {
        source = data.nodes.firstWhere((n) => n.id == edge.source);
        target = data.nodes.firstWhere((n) => n.id == edge.target);
      } catch (_) {
        continue;
      }

      final p1 = Offset(source.x, source.y);
      final p2 = Offset(target.x, target.y);
      nodePositions[source.id] = p1;
      nodePositions[target.id] = p2;

      Color edgeColor;
      if (edge.sentiment >= 0.6) {
        edgeColor = Colors.green;
      } else if (edge.sentiment <= 0.4 && edge.sentiment >= 0) {
        edgeColor = Colors.red;
      } else {
        edgeColor = Colors.grey;
      }

      final paint = Paint()
        ..color = edgeColor
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;

      canvas.drawLine(p1, p2, paint);
    }

    // Draw nodes
    for (final node in data.nodes) {
      final pos = nodePositions[node.id] ?? Offset(node.x, node.y);
      _drawNode(canvas, pos, node);
    }
  }

  void _drawNode(Canvas canvas, Offset pos, GraphNode node) {
    Color bgColor;
    Color borderColor;
    double radius;

    switch (node.type) {
      case 'journalist':
        bgColor = const Color(0xFFF3E5F5);
        borderColor = AppTheme.primaryPurple;
        radius = 24;
        break;
      case 'article':
        bgColor = const Color(0xFFE3F2FD);
        borderColor = Colors.blue;
        radius = 20;
        break;
      case 'entity':
        bgColor = const Color(0xFFFFF3E0);
        borderColor = Colors.orange;
        radius = 18;
        break;
      default:
        bgColor = Colors.grey;
        borderColor = Colors.grey;
        radius = 18;
    }

    // Shadow
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.08)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(pos, radius, shadowPaint);

    // Circle background
    final bgPaint = Paint()
      ..color = bgColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(pos, radius, bgPaint);

    // Border
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(pos, radius, borderPaint);

    // Label text
    final textSpan = TextSpan(
      text: node.label,
      style: TextStyle(
        color: borderColor,
        fontSize: node.type == 'journalist' ? 14 : 11,
        fontWeight: FontWeight.w600,
      ),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      pos - Offset(textPainter.width / 2, textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
