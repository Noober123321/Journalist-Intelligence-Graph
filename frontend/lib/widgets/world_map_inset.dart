import 'package:flutter/material.dart';

/// A small abstract world-map inset providing "Global Context".
/// Draws a simplified continent silhouette with dots for known locations.
class WorldMapInset extends StatelessWidget {
  const WorldMapInset({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 180,
      height: 110,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.public, size: 12, color: Color(0xFF9CA3AF)),
              const SizedBox(width: 4),
              Text(
                'Global Context',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF6B7280),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: CustomPaint(
              size: const Size(160, 80),
              painter: _AbstractWorldMapPainter(),
            ),
          ),
        ],
      ),
    );
  }
}

class _AbstractWorldMapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final landPaint = Paint()
      ..color = const Color(0xFFE5E7EB)
      ..style = PaintingStyle.fill;

    final dotPaint = Paint()
      ..color = const Color(0xFF871E87)
      ..style = PaintingStyle.fill;

    final linePaint = Paint()
      ..color = const Color(0xFF9CA3AF)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;

    // Simplified continent blobs (abstract shapes)
    // North America
    canvas.drawCircle(Offset(size.width * 0.18, size.height * 0.28), 10, landPaint);
    // South America
    canvas.drawCircle(Offset(size.width * 0.25, size.height * 0.65), 8, landPaint);
    // Europe
    canvas.drawCircle(Offset(size.width * 0.52, size.height * 0.22), 7, landPaint);
    // Africa
    canvas.drawCircle(Offset(size.width * 0.53, size.height * 0.55), 9, landPaint);
    // Asia
    canvas.drawCircle(Offset(size.width * 0.72, size.height * 0.25), 12, landPaint);
    // Australia
    canvas.drawCircle(Offset(size.width * 0.85, size.height * 0.70), 5, landPaint);

    // Grid lines
    for (int i = 1; i < 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
    for (int i = 1; i < 6; i++) {
      final x = size.width * i / 6;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }

    // Location dots (approximate positions for known entities)
    // Berlin
    canvas.drawCircle(Offset(size.width * 0.54, size.height * 0.24), 2.5, dotPaint);
    // Frankfurt
    canvas.drawCircle(Offset(size.width * 0.52, size.height * 0.26), 2, dotPaint);
    // Brussels
    canvas.drawCircle(Offset(size.width * 0.50, size.height * 0.23), 2, dotPaint);
    // New York
    canvas.drawCircle(Offset(size.width * 0.22, size.height * 0.27), 2.5, dotPaint);
    // California
    canvas.drawCircle(Offset(size.width * 0.12, size.height * 0.32), 2, dotPaint);
    // Germany (general)
    canvas.drawCircle(Offset(size.width * 0.53, size.height * 0.25), 1.5, dotPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
