import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../models/reminder.dart';
import '../theme/nudgilo_tokens.dart';

class ArrivalScreen extends StatefulWidget {
  const ArrivalScreen({
    super.key,
    required this.reminder,
    this.snoozeMinutes = 5,
    required this.onOpenChecklist,
    required this.onSnooze,
  });

  final Reminder reminder;
  final int snoozeMinutes;
  final VoidCallback onOpenChecklist;
  final Future<bool> Function() onSnooze;

  @override
  State<ArrivalScreen> createState() => _ArrivalScreenState();
}

class _ArrivalScreenState extends State<ArrivalScreen> {
  final Set<String> _checked = {};

  @override
  void initState() {
    super.initState();
    for (final item in widget.reminder.items) {
      if (item.checked) _checked.add(item.label);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nudgeAt = widget.reminder.nudgeAt;
    final clockText = DateFormat('h:mm').format(nudgeAt);
    final amPm = DateFormat('a').format(nudgeAt);
    final dateText = DateFormat('EEEE, d MMMM').format(nudgeAt);

    final items = widget.reminder.items.isNotEmpty
        ? widget.reminder.items.map((e) => e.label).toList()
        : ['Charger', 'Wallet'];

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF2B1420), Color(0xFF4A1F18), Color(0xFF1A0D12)],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                Text(clockText, style: NText.clock.copyWith(fontSize: 68)),
                const SizedBox(height: 4),
                Text(
                  '$dateText · $amPm',
                  style: NText.label.copyWith(color: const Color(0xFFF6C9BB)),
                ),
                const SizedBox(height: 22),

                // Lock-screen style notification card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: NColors.white,
                    borderRadius: BorderRadius.circular(NRadius.lg),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 24,
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Image.asset(
                              'assets/brand/logo_mark_indigo.png',
                              width: 20,
                              height: 20,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'NUDGILO · TRAVEL',
                            style: NText.eyebrow.copyWith(fontSize: 10),
                          ),
                          const Spacer(),
                          Text('now', style: NText.caption),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '🚌 You’re arriving in ${widget.reminder.leadMinutes > 0 ? widget.reminder.leadMinutes : 10} minutes',
                        style: NText.h3,
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Pack up before you get off. Your charger was plugged in at your seat.',
                        style: NText.body,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: items.map((label) {
                          final on = _checked.contains(label);
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                if (on) {
                                  _checked.remove(label);
                                } else {
                                  _checked.add(label);
                                }
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: on ? NColors.labsBg : NColors.canvas,
                                borderRadius: BorderRadius.circular(
                                  NRadius.chip,
                                ),
                                border: Border.all(
                                  color: on ? NColors.labs : NColors.line,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    on
                                        ? Icons.check_circle
                                        : Icons.circle_outlined,
                                    size: 16,
                                    color: on ? NColors.labs : NColors.muted,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    label,
                                    style: NText.label.copyWith(
                                      color: on ? NColors.labs : NColors.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                final updated = await widget.onSnooze();
                                if (updated &&
                                    context.mounted &&
                                    ModalRoute.of(context)?.isCurrent == true) {
                                  Navigator.of(context).pop();
                                }
                              },
                              icon: const Icon(Icons.snooze_rounded, size: 16),
                              label: Text('${widget.snoozeMinutes} min'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: NColors.brandSoft,
                                foregroundColor: NColors.brand,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    NRadius.button,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.of(context).pop();
                                widget.onOpenChecklist();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: NColors.travel,
                                foregroundColor: NColors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    NRadius.button,
                                  ),
                                ),
                              ),
                              child: const Text('Open checklist'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // Trip progress strip
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(NRadius.md),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.directions_bus_rounded,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Delhi',
                                  style: NText.caption.copyWith(
                                    color: const Color(0xFFF6C9BB),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${widget.reminder.title} · ${DateFormat('h:mm a').format(widget.reminder.eventAt)}',
                                    textAlign: TextAlign.end,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: NText.caption.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: const LinearProgressIndicator(
                                value: 0.85,
                                minHeight: 5,
                                backgroundColor: Colors.white24,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  NColors.travel,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),
                SvgPicture.asset(
                  'assets/illustrations/ill_travel_bus.svg',
                  width: 110,
                  height: 110,
                ),
                const SizedBox(height: 8),
                Text(
                  'Tick items right from the lock screen',
                  style: NText.caption.copyWith(color: const Color(0xFFF6C9BB)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
