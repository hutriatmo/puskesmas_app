import 'package:flutter/material.dart';

class ResponsiveLogo extends StatelessWidget {
  final String assetPath;
  final double minSize;
  final double maxSize;
  final double ratio; // fraction of available width

  const ResponsiveLogo({
    super.key,
    required this.assetPath,
    this.minSize = 72.0,
    this.maxSize = 140.0,
    this.ratio = 0.28,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final parentWidth =
          (constraints.maxWidth.isFinite && constraints.maxWidth > 0)
              ? constraints.maxWidth
              : MediaQuery.of(context).size.width;
      final size = (parentWidth * ratio).clamp(minSize, maxSize);

      // Outer green circle with an inner white circle to match logo style
      // Make inner size slightly larger and reduce padding so the asset has
      // more space and doesn't get visually cropped when used as a logo.
      final innerSize = (size * 0.80).clamp(minSize * 0.6, maxSize * 0.95);
      return Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: Color(0xFF138A72),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Container(
          width: innerSize,
          height: innerSize,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Padding(
            // reduce padding proportionally to innerSize so the image has
            // more visible area
            padding: EdgeInsets.all((innerSize * 0.06).clamp(4.0, 12.0)),
            child: Image.asset(
              assetPath,
              fit: BoxFit.contain,
              width: innerSize - (innerSize * 0.12),
              height: innerSize - (innerSize * 0.12),
            ),
          ),
        ),
      );
    });
  }
}
