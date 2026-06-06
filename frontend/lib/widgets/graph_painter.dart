import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/graph_state.dart';
import '../theme.dart';

/// [CustomPainter] that draws the entire graph (edges + nodes) in a single
/// canvas pass. Listens to [GraphState.frame] for repaint-only updates.
class GraphPainter extends CustomPainter {
  final GraphState state;

  GraphPainter(this.state) : super(repaint: state.frame);

  @override
  void paint(Canvas canvas, Size size) {
    _drawEdges(canvas);
    _drawNodes(canvas);
  }

  void _drawEdges(Canvas canvas) {
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final edge in state.edges) {
      final source = state.getNode(edge.sourceId);
      final target = state.getNode(edge.targetId);
      if (source == null || target == null) continue;

      final opacity = state.getEdgeOpacity(edge);
      if (opacity <= 0.01) continue;

      final color = _edgeColor(edge, source);
      paint
        ..color = color.withValues(alpha: color.a * opacity)
        ..strokeWidth = _edgeWidth(edge);

      canvas.drawLine(source.position, target.position, paint);
    }
  }

  void _drawNodes(Canvas canvas) {
    for (final node in state.nodes) {
      final opacity = state.getNodeOpacity(node.id);
      if (opacity <= 0.01) continue;

      final isSelected = state.selectedNodeId == node.id;
      _drawNode(canvas, node, opacity, isSelected);
    }
  }

  void _drawNode(
    Canvas canvas,
    GraphNodeModel node,
    double opacity,
    bool isSelected,
  ) {
    final center = node.position;

    switch (node.type) {
      case NodeType.journalist:
        _drawJournalistNode(canvas, center, node, opacity, isSelected);
        break;
      case NodeType.article:
        _drawArticleNode(canvas, center, node, opacity, isSelected);
        break;
      case NodeType.entity:
        _drawEntityNode(canvas, center, node, opacity, isSelected);
        break;
    }
  }

  // -------------------------------------------------------------------------
  // Journalist Node
  // -------------------------------------------------------------------------
  void _drawJournalistNode(
    Canvas canvas,
    Offset center,
    GraphNodeModel node,
    double opacity,
    bool isSelected,
  ) {
    final radius = node.radius;
    final fillColor = AppTheme.primaryPurpleLight.withValues(alpha: opacity);
    final borderColor = isSelected
        ? AppTheme.primaryPurple
        : AppTheme.primaryPurple.withValues(alpha: 0.6);
    final borderWidth = isSelected ? 3.0 : 2.0;

    // Shadow
    _drawNodeShadow(
      canvas,
      center,
      radius,
      isSelected ? 12.0 : 6.0,
      isSelected ? 2.0 : 0.0,
      AppTheme.primaryPurple.withValues(alpha: isSelected ? 0.25 : 0.12),
    );

    // Fill
    final fillPaint = Paint()..color = fillColor;
    canvas.drawCircle(center, radius, fillPaint);

    // Border
    final borderPaint = Paint()
      ..color = borderColor.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;
    canvas.drawCircle(center, radius, borderPaint);

    // Label (initials)
    _drawText(
      canvas,
      center,
      node.label,
      TextStyle(
        fontSize: radius * 0.55,
        fontWeight: FontWeight.w700,
        color: AppTheme.primaryPurple.withValues(alpha: opacity),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Article Node
  // -------------------------------------------------------------------------
  void _drawArticleNode(
    Canvas canvas,
    Offset center,
    GraphNodeModel node,
    double opacity,
    bool isSelected,
  ) {
    final radius = node.radius;
    final width = radius * 2.6;
    final height = radius * 2.0;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: width, height: height),
      const Radius.circular(10),
    );

    final fillColor = const Color(0xFFE3F2FD).withValues(alpha: opacity);
    final borderColor = isSelected
        ? Colors.blue.shade700
        : Colors.blue.shade300;
    final borderWidth = isSelected ? 2.5 : 1.5;

    // Shadow
    _drawRRectShadow(
      canvas,
      rect,
      isSelected ? 10.0 : 4.0,
      isSelected ? 1.0 : 0.0,
      Colors.blue.withValues(alpha: isSelected ? 0.25 : 0.10),
    );

    // Fill
    final fillPaint = Paint()..color = fillColor;
    canvas.drawRRect(rect, fillPaint);

    // Border
    final borderPaint = Paint()
      ..color = borderColor.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;
    canvas.drawRRect(rect, borderPaint);

    // Icon
    _drawIcon(
      canvas,
      center,
      Icons.article_outlined,
      radius * 0.9,
      Colors.blue.shade700,
      opacity,
    );
  }

  // -------------------------------------------------------------------------
  // Entity Node
  // -------------------------------------------------------------------------
  void _drawEntityNode(
    Canvas canvas,
    Offset center,
    GraphNodeModel node,
    double opacity,
    bool isSelected,
  ) {
    final radius = node.radius;
    final fillColor = AppTheme.entityTypeBg.withValues(alpha: opacity);
    final borderColor = isSelected
        ? AppTheme.entityTypeColor
        : AppTheme.entityTypeColor.withValues(alpha: 0.6);
    final borderWidth = isSelected ? 2.5 : 1.5;

    // Shadow
    _drawNodeShadow(
      canvas,
      center,
      radius,
      isSelected ? 10.0 : 4.0,
      isSelected ? 1.0 : 0.0,
      AppTheme.entityTypeColor.withValues(alpha: isSelected ? 0.25 : 0.12),
    );

    // Fill
    final fillPaint = Paint()..color = fillColor;
    canvas.drawCircle(center, radius, fillPaint);

    // Border
    final borderPaint = Paint()
      ..color = borderColor.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;
    canvas.drawCircle(center, radius, borderPaint);

    // Icon (or fallback label if icon is too generic)
    final icon = node.displayIcon;
    final iconSize = radius * 0.85;
    _drawIcon(
      canvas,
      center,
      icon,
      iconSize,
      AppTheme.entityTypeColor,
      opacity,
    );
  }

  // -------------------------------------------------------------------------
  // Drawing helpers
  // -------------------------------------------------------------------------
  void _drawNodeShadow(
    Canvas canvas,
    Offset center,
    double radius,
    double blur,
    double spread,
    Color color,
  ) {
    if (color.a <= 0.01) return;
    final shadowPaint = Paint()
      ..color = color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
    canvas.drawCircle(center, radius + spread, shadowPaint);
  }

  void _drawRRectShadow(
    Canvas canvas,
    RRect rect,
    double blur,
    double spread,
    Color color,
  ) {
    if (color.a <= 0.01) return;
    final shadowPaint = Paint()
      ..color = color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
    final shadowRect = RRect.fromRectAndRadius(
      rect.outerRect.inflate(spread),
      const Radius.circular(10),
    );
    canvas.drawRRect(shadowRect, shadowPaint);
  }

  void _drawText(
    Canvas canvas,
    Offset center,
    String text,
    TextStyle style,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );
    painter.layout();
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  void _drawIcon(
    Canvas canvas,
    Offset center,
    IconData icon,
    double size,
    Color color,
    double opacity,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: 'MaterialIcons',
          fontSize: size,
          color: color.withValues(alpha: opacity),
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );
    painter.layout();
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  // -------------------------------------------------------------------------
  // Edge styling
  // -------------------------------------------------------------------------
  Color _edgeColor(GraphEdgeModel edge, GraphNodeModel source) {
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
  bool shouldRepaint(covariant GraphPainter oldDelegate) => true;
}
