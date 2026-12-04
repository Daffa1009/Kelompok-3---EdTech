import 'package:flutter/material.dart';
import 'app_colors.dart';

class NeoBox extends StatefulWidget {
  final Widget child;
  final Color color;
  final double shadowOffset;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  const NeoBox({
    super.key,
    required this.child,
    this.color = AppColors.white,
    this.shadowOffset = 4,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  State<NeoBox> createState() => _NeoBoxState();
}

class _NeoBoxState extends State<NeoBox> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final offset = _pressed ? 0.0 : widget.shadowOffset;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 60),
        transform: Matrix4.translationValues(
            _pressed ? widget.shadowOffset : 0,
            _pressed ? widget.shadowOffset : 0,
            0),
        decoration: BoxDecoration(
          color: widget.color,
          border: Border.all(color: AppColors.black, width: 3),
          borderRadius: BorderRadius.circular(4),
          boxShadow: offset == 0
              ? []
              : [
                  BoxShadow(
                      color: AppColors.black,
                      offset: Offset(offset, offset),
                      blurRadius: 0),
                ],
        ),
        padding: widget.padding,
        child: widget.child,
      ),
    );
  }
}
