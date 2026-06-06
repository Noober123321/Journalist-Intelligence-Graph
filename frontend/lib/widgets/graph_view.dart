import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../state/graph_state.dart';
import 'graph_painter.dart';

/// The main graph visualization widget.
///
/// Renders a force-directed graph using a single [CustomPaint] for both edges
/// and nodes. Uses an externally managed [GraphState] so that parent widgets
/// (e.g. filter panels) can control filtering and selection.
class GraphView extends StatefulWidget {
  final GraphState state;

  const GraphView({super.key, required this.state});

  @override
  State<GraphView> createState() => _GraphViewState();
}

class _GraphViewState extends State<GraphView>
    with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  late final GraphPainter _painter;

  @override
  void initState() {
    super.initState();
    _painter = GraphPainter(widget.state);
    _startTicker();
  }

  void _startTicker() {
    _ticker = createTicker((_) => widget.state.tick());
    _ticker!.start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    final localPos = details.localPosition;
    String? tappedNodeId;

    // Iterate in reverse so top-most nodes are checked first
    for (int i = widget.state.nodes.length - 1; i >= 0; i--) {
      final node = widget.state.nodes[i];
      final opacity = widget.state.getNodeOpacity(node.id);
      if (opacity <= 0.01) continue;

      // Article hit area is slightly larger than the visual radius
      double hitRadius = node.radius;
      if (node.isArticle) hitRadius = node.radius * 1.3;

      final dist = (node.position - localPos).distance;
      if (dist <= hitRadius) {
        tappedNodeId = node.id;
        break;
      }
    }

    if (tappedNodeId == widget.state.selectedNodeId) {
      widget.state.selectNode(null);
    } else {
      widget.state.selectNode(tappedNodeId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    // Set canvas size to screen size minus sidebar / padding
    final canvasW = size.width >= 800 ? size.width - 260 : size.width;
    final canvasH = size.height >= 600 ? size.height - 80 : size.height;
    GraphState.setCanvasSize(canvasW, canvasH);

    return InteractiveViewer(
      boundaryMargin: const EdgeInsets.all(double.infinity),
      constrained: false,
      minScale: 0.1,
      maxScale: 5.0,
      child: SizedBox(
        width: GraphState.canvasWidth,
        height: GraphState.canvasHeight,
        child: GestureDetector(
          onTapDown: _onTapDown,
          behavior: HitTestBehavior.opaque,
          child: CustomPaint(
            size: Size(GraphState.canvasWidth, GraphState.canvasHeight),
            painter: _painter,
          ),
        ),
      ),
    );
  }
}
