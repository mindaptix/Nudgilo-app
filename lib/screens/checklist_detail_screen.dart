import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/nudgilo_tokens.dart';

class ChecklistDetailScreen extends StatefulWidget {
  const ChecklistDetailScreen({super.key, this.initialType = 'travel'});

  final String initialType; // 'travel' or 'hotel'

  @override
  State<ChecklistDetailScreen> createState() => _ChecklistDetailScreenState();
}

class _ChecklistDetailScreenState extends State<ChecklistDetailScreen> {
  late String _type;
  final _addController = TextEditingController();

  final Map<String, List<_ChecklistGroup>> _data = {
    'travel': [
      _ChecklistGroup('Plugged in', [
        _ClItem('🔌', 'Charger', 'At your seat socket', true),
        _ClItem('🔋', 'Power bank', 'Charging in side pocket', false),
      ]),
      _ChecklistGroup('Pockets', [
        _ClItem('👛', 'Wallet', 'Last seen: jacket pocket', false),
        _ClItem('🪪', 'ID card', '', false),
        _ClItem('🎫', 'Ticket', 'In your email', false),
      ]),
      _ChecklistGroup('Around your seat', [
        _ClItem('🎧', 'Headphones', 'Seat-back pouch', false),
        _ClItem('💧', 'Water bottle', '', false),
        _ClItem('🧥', 'Jacket', 'Overhead rack', false),
      ]),
    ],
    'hotel': [
      _ChecklistGroup('Room sweep', [
        _ClItem('🔌', 'Charging sockets', 'Bedside & desk', false),
        _ClItem('🚪', 'Wardrobe & safe', 'Safe code 2580', false),
        _ClItem('🛁', 'Bathroom', 'Toiletries, razor', false),
        _ClItem('🛏️', 'Under the bed', '', false),
      ]),
      _ChecklistGroup('Must return', [
        _ClItem('💳', 'Key card', 'Drop at reception', false),
      ]),
      _ChecklistGroup('Essentials', [
        _ClItem('👛', 'Wallet', '', false),
        _ClItem('🛂', 'Passport', 'Hotel safe', false),
        _ClItem('💻', 'Laptop', 'Desk drawer', false),
      ]),
    ],
  };

  @override
  void initState() {
    super.initState();
    _type = widget.initialType == 'hotel' ? 'hotel' : 'travel';
  }

  @override
  void dispose() {
    _addController.dispose();
    super.dispose();
  }

  void _resetAll() {
    setState(() {
      for (final g in _data[_type]!) {
        for (final it in g.items) {
          it.checked = false;
        }
      }
    });
  }

  void _addCustom() {
    final text = _addController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      final groups = _data[_type]!;
      if (groups.last.title != 'Added by you') {
        groups.add(_ChecklistGroup('Added by you', []));
      }
      groups.last.items.add(_ClItem('📌', text, '', false));
      _addController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final groups = _data[_type]!;
    final allItems = groups.expand((g) => g.items).toList();
    final checkedCount = allItems.where((x) => x.checked).length;
    final total = allItems.length;
    final allDone = total > 0 && checkedCount == total;

    final isTravel = _type == 'travel';
    final heroGradient = allDone
        ? const LinearGradient(
            colors: [Color(0xFF17A06A), Color(0xFF0E8054)],
          )
        : isTravel
            ? const LinearGradient(
                colors: [Color(0xFFF2603D), Color(0xFFD94322)],
              )
            : const LinearGradient(
                colors: [Color(0xFF0E9F9A), Color(0xFF087571)],
              );

    return Scaffold(
      backgroundColor: NColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar: Back | Travel/Hotel switcher | Reset
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDEBF5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        _SegBtn(
                          label: '🚌 Travel',
                          selected: isTravel,
                          onTap: () => setState(() => _type = 'travel'),
                        ),
                        _SegBtn(
                          label: '🏨 Hotel',
                          selected: !isTravel,
                          onTap: () => setState(() => _type = 'hotel'),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    onPressed: _resetAll,
                    tooltip: 'Reset',
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
                children: [
                  // Hero Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: heroGradient,
                      borderRadius: BorderRadius.circular(NRadius.xl),
                    ),
                    child: Row(
                      children: [
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 68,
                              height: 68,
                              child: CircularProgressIndicator(
                                value: total == 0 ? 0 : checkedCount / total,
                                strokeWidth: 6,
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.25),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            ),
                            Text(
                              '$checkedCount/$total',
                              style: NText.label.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  allDone
                                      ? 'ALL PACKED'
                                      : (isTravel
                                          ? 'NUDGE AT 4:50 AM'
                                          : 'NUDGE AT 10:45 AM'),
                                  style: NText.eyebrow.copyWith(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                isTravel ? 'Bus to Jaipur' : 'Hotel Lumen',
                                style: NText.h2.copyWith(color: Colors.white),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isTravel
                                    ? 'Arrives 5:00 AM · Seat 14B'
                                    : 'Room 412 · Checkout 11:00 AM',
                                style: NText.caption.copyWith(
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SvgPicture.asset(
                          allDone
                              ? 'assets/illustrations/ill_suitcase_done.svg'
                              : (isTravel
                                  ? 'assets/illustrations/ill_suitcase_yellow.svg'
                                  : 'assets/illustrations/ill_hotel.svg'),
                          width: 56,
                          height: 56,
                        ),
                      ],
                    ),
                  ),

                  if (allDone) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: NColors.labsBg,
                        borderRadius: BorderRadius.circular(NRadius.lg),
                        border: Border.all(
                          color: NColors.labs.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        children: [
                          const Text('🎒', style: TextStyle(fontSize: 32)),
                          const SizedBox(height: 6),
                          const Text(
                            'Everything’s with you.',
                            style: NText.h3,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Nudge cleared. Have a smooth ${isTravel ? 'trip' : 'checkout'}!',
                            style: NText.caption,
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  // Groups
                  for (final g in groups) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(g.title.toUpperCase(), style: NText.eyebrow),
                        Text(
                          '${g.items.where((x) => x.checked).length}/${g.items.length}',
                          style: NText.caption.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final item in g.items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: NColors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(NRadius.md),
                            side: BorderSide(
                              color: item.checked
                                  ? NColors.labs.withValues(alpha: 0.35)
                                  : NColors.line,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(NRadius.md),
                            onTap: () =>
                                setState(() => item.checked = !item.checked),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    item.emoji,
                                    style: const TextStyle(fontSize: 20),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.name,
                                          style: NText.label.copyWith(
                                            color: item.checked
                                                ? NColors.muted
                                                : NColors.ink,
                                            decoration: item.checked
                                                ? TextDecoration.lineThrough
                                                : null,
                                          ),
                                        ),
                                        if (item.hint.isNotEmpty)
                                          Text(item.hint, style: NText.caption),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    item.checked
                                        ? Icons.check_circle
                                        : Icons.circle_outlined,
                                    color: item.checked
                                        ? NColors.labs
                                        : NColors.muted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                  ],

                  // Add custom item
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _addController,
                          onSubmitted: (_) => _addCustom(),
                          decoration: InputDecoration(
                            hintText: 'Add something you always forget…',
                            filled: true,
                            fillColor: NColors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(NRadius.md),
                              borderSide: const BorderSide(color: NColors.line),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(NRadius.md),
                              borderSide: const BorderSide(color: NColors.line),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _addCustom,
                        icon: const Icon(Icons.add),
                        style: IconButton.styleFrom(
                          backgroundColor: NColors.brand,
                        ),
                      ),
                    ],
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

class _SegBtn extends StatelessWidget {
  const _SegBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? NColors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: NText.caption.copyWith(
            color: selected ? NColors.ink : NColors.muted,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _ChecklistGroup {
  _ChecklistGroup(this.title, this.items);
  final String title;
  final List<_ClItem> items;
}

class _ClItem {
  _ClItem(this.emoji, this.name, this.hint, this.checked);
  final String emoji;
  final String name;
  final String hint;
  bool checked;
}
