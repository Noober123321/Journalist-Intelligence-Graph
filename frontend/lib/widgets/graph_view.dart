import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../state/graph_state.dart';
import 'graph_edge_painter.dart';
import 'graph_node_widget.dart';

/// The main graph visualization widget.
///
/// Renders a force-directed graph using real Flutter widgets for nodes and
/// [CustomPaint] for edges. Expects an externally managed [GraphState] so
/// that parent widgets (e.g. filter panels) can control filtering and selection.
class GraphView extends StatefulWidget {
  final GraphState state;

  const GraphView({super.key, required this.state});

  @override
  State<GraphView> createState() => _GraphViewState();
}

class _GraphViewState extends State<GraphView>
    with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  late final GraphEdgePainter _edgePainter;

  @override
  void initState() {
    super.initState();
    _edgePainter = GraphEdgePainter(widget.state);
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

  void _onNodeTap(String nodeId) {
    if (widget.state.selectedNodeId == nodeId) {
      widget.state.selectNode(null);
    } else {
      widget.state.selectNode(nodeId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        return InteractiveViewer(
          boundaryMargin: const EdgeInsets.all(200),
          minScale: 0.4,
          maxScale: 4.0,
          child: SizedBox(
            width: GraphState.canvasWidth,
            height: GraphState.canvasHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Edges layer
                CustomPaint(
                  size: Size(GraphState.canvasWidth, GraphState.canvasHeight),
                  painter: _edgePainter,
                ),
                // Nodes layer
                ..._buildNodeWidgets(),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildNodeWidgets() {
    final widgets = <Widget>[];
    for (final node in widget.state.nodes) {
      final opacity = widget.state.getNodeOpacity(node.id);
      if (opacity <= 0.01) continue;

      final isSelected = widget.state.selectedNodeId == node.id;

      widgets.add(
        GraphNodeWidget(
          node: node,
          opacity: opacity,
          isSelected: isSelected,
          onTap: () => _onNodeTap(node.id),
        ),
      );
    }
    return widgets;
  }
}
