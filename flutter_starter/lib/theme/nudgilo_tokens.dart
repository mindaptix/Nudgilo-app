// Nudgilo design tokens — prototype (nudgilo-prototype.html) se exact values.
// Isko lib/theme/ mein copy karo. Font: Plus Jakarta Sans (google_fonts package).
import 'package:flutter/material.dart';

class NColors {
  NColors._();
  // Brand
  static const brandDeep = Color(0xFF2001BE); // splash bg + logo indigo (exact)
  static const brand = Color(0xFF2D10D2); // primary buttons, active states
  static const brandInk = Color(0xFF16008A);
  static const brandSoft = Color(0xFFEEEAFF);
  static const brandTint = Color(0xFFF6F4FF);

  // Neutrals
  static const ink = Color(0xFF16132E); // main text
  static const ink2 = Color(0xFF4A4664); // secondary text
  static const muted = Color(0xFF8A86A0); // captions
  static const line = Color(0xFFECE9F4); // borders/dividers
  static const canvas = Color(0xFFF7F6FB); // screen bg
  static const white = Color(0xFFFFFFFF);
  static const illustrationInk = Color(0xFF1B1640); // outlines in SVG art

  // Categories (color + light bg)
  static const meeting = Color(0xFF5B3DF5), meetingBg = Color(0xFFEFEBFF);
  static const travel = Color(0xFFF2603D), travelBg = Color(0xFFFFEDE6);
  static const hotel = Color(0xFF0E9F9A), hotelBg = Color(0xFFDCF5F2);
  static const personal = Color(0xFFE8970C), personalBg = Color(0xFFFFF3D9);
  static const wake = Color(0xFF2F80ED), wakeBg = Color(0xFFE3EEFF);
  static const labs = Color(0xFF17A06A), labsBg = Color(0xFFE0F6EB); // done + Labs
  static const success = Color(0xFF7CF0B5); // on dark screens
  static const pink = Color(0xFFFF4FA3);

  // AI / voice gradient (mic FAB, orb, avatar)
  static const aiGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF5B3DF5), Color(0xFFA23DF5), Color(0xFFFF4FA3)],
    stops: [0, .55, 1],
  );

  // Dark screen backgrounds
  static const voiceBg = RadialGradient(
    center: Alignment(0, -1), radius: 1.3,
    colors: [Color(0xFF3B1FE0), Color(0xFF1C0690), Color(0xFF0E0451)],
    stops: [0, .45, 1],
  );
  static const alertBg = RadialGradient(
    center: Alignment(0, -.64), radius: 1.2,
    colors: [Color(0xFF6A4BFF), Color(0xFF2D10D2), Color(0xFF12046A), Color(0xFF0A0240)],
    stops: [0, .38, .75, 1],
  );
  static const heroCard = RadialGradient(
    center: Alignment(1, -1), radius: 1.2,
    colors: [Color(0xFF7B5CFF), Color(0xFF2D10D2), Color(0xFF1A0398)],
    stops: [0, .45, 1],
  );
}

class NRadius {
  NRadius._();
  static const sm = 12.0, md = 18.0, lg = 24.0, xl = 28.0;
  static const button = 18.0; // 54px height buttons
  static const chip = 12.0; // 34px height chips
  static const sheet = 30.0; // bottom sheet top corners
  static const device = 44.0;
}

class NSpace {
  NSpace._();
  static const page = 22.0; // horizontal screen padding
  static const xs = 4.0, s = 8.0, m = 12.0, l = 16.0, xl = 24.0;
  static const buttonHeight = 54.0, chipHeight = 34.0, bottomNav = 92.0, fab = 64.0;
}

class NMotion {
  NMotion._();
  static const fast = Duration(milliseconds: 200);
  static const normal = Duration(milliseconds: 380);
  static const curve = Cubic(.22, .8, .25, 1); // --ease
}

/// Text styles — Plus Jakarta Sans. Letter spacing negative for headings.
class NText {
  NText._();
  static const _f = 'PlusJakartaSans';
  static const display = TextStyle(fontFamily: _f, fontSize: 29, fontWeight: FontWeight.w700, letterSpacing: -1, height: 1.15, color: NColors.ink);
  static const h1 = TextStyle(fontFamily: _f, fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -.7, color: NColors.ink);
  static const h2 = TextStyle(fontFamily: _f, fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -.4, color: NColors.ink);
  static const h3 = TextStyle(fontFamily: _f, fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -.2, color: NColors.ink);
  static const body = TextStyle(fontFamily: _f, fontSize: 14, fontWeight: FontWeight.w500, height: 1.55, color: NColors.ink2);
  static const label = TextStyle(fontFamily: _f, fontSize: 12.5, fontWeight: FontWeight.w600, color: NColors.ink2);
  static const caption = TextStyle(fontFamily: _f, fontSize: 11.5, fontWeight: FontWeight.w500, color: NColors.muted);
  static const eyebrow = TextStyle(fontFamily: _f, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: NColors.muted);
  static const button = TextStyle(fontFamily: _f, fontSize: 15, fontWeight: FontWeight.w700);
  static const clock = TextStyle(fontFamily: _f, fontSize: 76, fontWeight: FontWeight.w700, letterSpacing: -3, height: 1, color: Colors.white);
  static const transcript = TextStyle(fontFamily: _f, fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: -.4, height: 1.38, color: Colors.white);
}

/// Reminder categories — har jagah ye hi use karo (card border, tag, thumb, Save button color).
enum ReminderCategory {
  meeting('Meeting', NColors.meeting, NColors.meetingBg, 'assets/illustrations/ill_meeting.svg', 'assets/icons/ic_video.svg'),
  travel('Travel', NColors.travel, NColors.travelBg, 'assets/illustrations/ill_travel_bus.svg', 'assets/icons/ic_bus.svg'),
  hotel('Hotel', NColors.hotel, NColors.hotelBg, 'assets/illustrations/ill_hotel.svg', 'assets/icons/ic_hotel.svg'),
  personal('Personal', NColors.personal, NColors.personalBg, 'assets/illustrations/ill_personal.svg', 'assets/icons/ic_star.svg'),
  wake('Wake-up', NColors.wake, NColors.wakeBg, 'assets/illustrations/ill_wake_up.svg', 'assets/icons/ic_clock.svg');

  const ReminderCategory(this.label, this.color, this.bg, this.illustration, this.icon);
  final String label;
  final Color color;
  final Color bg;
  final String illustration;
  final String icon;
}

/// Mascot "Nudgi" moods → asset path.
enum MascotMood { happy, wave, talk, cheer, sleep }

String mascotAsset(MascotMood mood, {bool onDark = false}) {
  final light = onDark && (mood == MascotMood.wave || mood == MascotMood.cheer || mood == MascotMood.sleep);
  return 'assets/illustrations/mascot_${mood.name}${light ? '_light' : ''}.svg';
}
