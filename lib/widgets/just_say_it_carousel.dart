import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/nudgilo_tokens.dart';

class JustSayItCarousel extends StatelessWidget {
  final VoidCallback onTapSample;

  const JustSayItCarousel({super.key, required this.onTapSample});

  static const _samples = [
    (ReminderCategory.meeting, '“Aaj 10 baje Rahul ke saath meeting hai…”'),
    (
      ReminderCategory.travel,
      '“Meri bus 5 baje pahunchegi, charger yaad dila dena”',
    ),
    (
      ReminderCategory.wake,
      '“7 baje utha dena, aur 10 baje Alex ke saath meeting hai” · 2 in 1',
    ),
    (
      ReminderCategory.hotel,
      '“Kal 11 baje checkout hai, key card check karwa dena”',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(child: Text('Just say it', style: NText.h3)),
            const SizedBox(width: 8),
            Text(
              'Try a sample',
              style: NText.caption.copyWith(
                color: NColors.brand,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 122,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _samples.length,
            separatorBuilder: (context, index) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final (cat, quote) = _samples[index];
              return GestureDetector(
                onTap: onTapSample,
                child: Container(
                  width: 200,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: NColors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: NColors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: cat.bg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: SvgPicture.asset(cat.illustration),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: Text(
                          quote,
                          style: NText.caption.copyWith(
                            color: NColors.ink2,
                            fontSize: 12,
                            height: 1.4,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
