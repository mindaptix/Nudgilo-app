import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/reminder.dart';
import '../theme/nudgilo_tokens.dart';
import 'checklist_detail_screen.dart';

class ListsScreen extends StatelessWidget {
  const ListsScreen({
    super.key,
    required this.reminders,
    required this.onToggleItem,
    this.onCreateNew,
  });

  final List<Reminder> reminders;
  final void Function(Reminder, int) onToggleItem;
  final VoidCallback? onCreateNew;

  @override
  Widget build(BuildContext context) {
    final checklists = reminders
        .where((reminder) => reminder.items.isNotEmpty)
        .toList();

    return Scaffold(
      backgroundColor: NColors.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: NSpace.page,
            vertical: 14,
          ),
          children: [
            // Header (.home-head)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Before you leave',
                      style: NText.caption.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: NColors.muted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Checklists',
                      style: NText.h1.copyWith(
                        fontSize: 24,
                        letterSpacing: -0.7,
                      ),
                    ),
                  ],
                ),
                if (onCreateNew != null)
                  GestureDetector(
                    onTap: onCreateNew,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: NColors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: NColors.line),
                      ),
                      child: const Icon(
                        Icons.add_rounded,
                        color: NColors.ink,
                        size: 20,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // 2 Gradient Leave Tiles (.leave-grid)
            Row(
              children: [
                Expanded(
                  child: _LeaveGradientTile(
                    title: 'Travel essentials',
                    subtitle: '8 items',
                    icon: Icons.directions_bus_rounded,
                    illustration:
                        'assets/illustrations/ill_suitcase_yellow.svg',
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFF8A5B), Color(0xFFF2603D)],
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const ChecklistDetailScreen(initialType: 'travel'),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _LeaveGradientTile(
                    title: 'Hotel checkout',
                    subtitle: '8 items',
                    icon: Icons.hotel_rounded,
                    illustration: 'assets/illustrations/ill_hotel.svg',
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF22C3B5), Color(0xFF0E8F8A)],
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const ChecklistDetailScreen(initialType: 'hotel'),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),
            const Text('Attached to reminders', style: NText.h3),
            const SizedBox(height: 10),

            if (checklists.isEmpty)
              Material(
                color: NColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(NRadius.lg),
                  side: const BorderSide(color: NColors.line),
                ),
                child: const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Add checklist items to a reminder to see them here.',
                    style: NText.body,
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              for (final reminder in checklists) ...[
                Material(
                  color: NColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(NRadius.lg),
                    side: BorderSide(
                      color: reminder.category.color.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: reminder.category.bg,
                              borderRadius: BorderRadius.circular(NRadius.sm),
                            ),
                            child: SvgPicture.asset(
                              reminder.category.illustration,
                            ),
                          ),
                          title: Text(reminder.title, style: NText.h3),
                        ),
                        for (final (index, item) in reminder.items.indexed)
                          CheckboxListTile(
                            value: item.checked,
                            activeColor: reminder.category.color,
                            title: Text(item.label),
                            onChanged: (_) => onToggleItem(reminder, index),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

            const SizedBox(height: 22),
            const Text('Templates', style: NText.h3),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: NColors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: NColors.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _TemplateRow(
                    emoji: '🏋️',
                    title: 'Gym bag',
                    subtitle: 'Shoes, towel, bottle',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const ChecklistDetailScreen(initialType: 'travel'),
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: NColors.line),
                  _TemplateRow(
                    emoji: '✈️',
                    title: 'Flight day',
                    subtitle: 'Passport, boarding pass, charger',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const ChecklistDetailScreen(initialType: 'travel'),
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: NColors.line),
                  _TemplateRow(
                    emoji: '💼',
                    title: 'Office',
                    subtitle: 'Laptop, ID card, keys',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const ChecklistDetailScreen(initialType: 'hotel'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _LeaveGradientTile extends StatelessWidget {
  const _LeaveGradientTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.illustration,
    required this.gradient,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String illustration;
  final Gradient gradient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 144),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -12,
              top: -8,
              child: Opacity(
                opacity: 0.92,
                child: SvgPicture.asset(illustration, width: 78, height: 78),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(icon, color: Colors.white, size: 20),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    style: NText.h3.copyWith(color: Colors.white, fontSize: 15),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: NText.caption.copyWith(
                      fontSize: 11.5,
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplateRow extends StatelessWidget {
  const _TemplateRow({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String emoji;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: NColors.canvas,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Center(
                child: Text(emoji, style: const TextStyle(fontSize: 18)),
              ),
            ),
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
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: NText.caption.copyWith(
                      fontSize: 11.5,
                      color: NColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.add_rounded, color: NColors.ink2, size: 20),
          ],
        ),
      ),
    );
  }
}
