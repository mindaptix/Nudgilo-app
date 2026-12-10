import 'package:flutter/material.dart';

import '../theme/nudgilo_tokens.dart';

/// Animated pill toggle switch matching the Nudgilo design system.
class NudgiloToggle extends StatelessWidget {
  const NudgiloToggle({
    super.key,
    required this.value,
    this.onChanged,
    this.activeColor = NColors.brand,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    final pill = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: NMotion.curve,
      width: 50,
      height: 30,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: value ? activeColor : const Color(0xFFDCD8E8),
        borderRadius: BorderRadius.circular(30),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 220),
        curve: NMotion.curve,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
        ),
      ),
    );

    if (onChanged == null) return pill;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged!(!value),
      child: pill,
    );
  }
}

/// Rounded white card container with a subtle border for grouped rows.
class NudgiloGroupCard extends StatelessWidget {
  const NudgiloGroupCard({
    super.key,
    required this.children,
    this.margin = const EdgeInsets.only(bottom: 14),
    this.borderRadius = 20,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry margin;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Material(
        color: NColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
          side: const BorderSide(color: NColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      ),
    );
  }
}

/// Standard row inside a [NudgiloGroupCard] with leading badge, title, subtitle, and trailing widget.
class NudgiloGroupRow extends StatelessWidget {
  const NudgiloGroupRow({
    super.key,
    required this.leading,
    required this.title,
    this.titleColor,
    this.subtitle,
    this.trailing = const SizedBox.shrink(),
    this.onTap,
  });

  final Widget leading;
  final String title;
  final Color? titleColor;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: NText.label.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: titleColor ?? NColors.ink,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: NText.caption.copyWith(
                        fontSize: 11.5,
                        color: NColors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing,
          ],
        ),
      ),
    );
  }
}

/// 34x34 rounded icon badge used in settings, checklists, and app detail rows.
class NudgiloMiniIcon extends StatelessWidget {
  const NudgiloMiniIcon({
    super.key,
    required this.icon,
    required this.color,
    required this.bg,
    this.size = 34,
    this.iconSize = 18,
    this.borderRadius = 11,
  });

  final IconData icon;
  final Color color;
  final Color bg;
  final double size;
  final double iconSize;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Icon(icon, color: color, size: iconSize),
    );
  }
}
