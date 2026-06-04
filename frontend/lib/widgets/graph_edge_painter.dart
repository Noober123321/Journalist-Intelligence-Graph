import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/graph_state.dart';
import '../theme.dart';

/// [CustomPainter] that draws edges between nodes with sentiment-based
/// coloring and per-edge opacity support.
class GraphEdgePainter extends CustomPainter {
  final GraphState state;

  GraphEdgePainter(this.state) : super(repaint: state);

  @override
  void paint(Canvas canvas, Size size) {
    for (final edge in state.edges) {
      final source = state.getNode(edge.sourceId);
      final target = state.getNode(edge.targetId);
      if (source == null || target == null) continue;

      final opacity = state.getEdgeOpacity(edge);
      if (opacity <= 0.01) continue;

      final p1 = source.position;
      final p2 = target.position;

      final color = _edgeColor(edge);
      final paint = Paint()
        ..color = color.withValues(alpha: color.a * opacity)
        ..strokeWidth = _edgeWidth(edge)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(p1, p2, paint);
    }
  }

  Color _edgeColor(GraphEdgeModel edge) {
    final source = state.getNode(edge.sourceId);
    if (source == null) return Colors.grey;

    // Journalist -> Article edge: color by article sentiment
    if (source.isJournalist && edge.sentiment >= 0) {
      if (edge.sentiment >= 0.6) return AppTheme.sentimentPositive;
      if (edge.sentiment <= 0.4) return AppTheme.sentimentNegative;
      return AppTheme.sentimentNeutral;
    }

    // Article -> Entity edge: neutral gray
    return Colors.grey.shade400;
  }

  double _edgeWidth(GraphEdgeModel edge) {
    if (edge.sentiment >= 0) {
      // Journalist -> Article
      return 2.0;
    }
    return 1.2;
  }

  @override
  bool shouldRepaint(covariant GraphEdgePainter oldDelegate) => true;
}
