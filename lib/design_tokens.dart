import 'package:flutter/material.dart';

/// ---------------------------------------------------------------------------
/// Design tokens for 超级提醒.
///
/// Everything visual should come from here. If a value is missing, add it to the
/// scale instead of hard-coding it at the call site — that is the whole point.
///
/// Contrast ratios in the comments are measured against white (`surface`) unless
/// another background is named, using the WCAG 2.x relative-luminance formula.
/// ---------------------------------------------------------------------------

/// Brand ramp, 50 → 900. One hue, ten steps, no ad-hoc purples.
abstract final class MemoColor {
  static const voiceAuraCyan = Color(0xFF5EEAD4);
  static const cardDarkRim = Color(0x14FFFFFF); // 8% crisp edge on dark cards
  /// 360° circular rainbow audio spectrum stops (dark luminous / light vivid).
  static const spectrumGold = Color(0xFFFFDE7A);
  static const spectrumPeach = Color(0xFFFF9B8C);
  static const spectrumPink = Color(0xFFFF86C8);
  static const spectrumViolet = Color(0xFFB394FF);
  static const spectrumCyan = Color(0xFF68F0E8);
  static const spectrumGoldLight = Color(0xFFEDA31F);
  static const spectrumPeachLight = Color(0xFFF06A6A);
  static const spectrumPinkLight = Color(0xFFE5539D);
  static const spectrumVioletLight = Color(0xFF7B57F5);
  static const spectrumCyanLight = Color(0xFF14A8B8);
  static const brand50 = Color(0xFFF7F4FF);
  static const brand100 = Color(0xFFF0ECFF); // lavender — tints, chips
  static const brand200 = Color(0xFFDDD2FF); // borders on tinted surfaces
  static const brand300 = Color(0xFFC0AAFB);
  static const brand400 = Color(0xFF8E6BF5);
  static const brand500 = Color(0xFF7252F6); // primary fill, icons on white (3.6:1)
  static const brand600 = Color(0xFF5B3FD9);
  static const brand700 = Color(0xFF5334CC); // text on brand100 (6.65:1)
  static const brand800 = Color(0xFF3E2699);
  static const brand900 = Color(0xFF2B1A6B); // gradient end / deepest ink

  /// Neutrals.
  static const ink = Color(0xFF25213A); // 15.6:1 — headings and body
  static const inkSoft = Color(0xFF4A4460); // 9.1:1 — secondary headings
  static const muted = Color(0xFF6B6484); // 5.5:1 on white, 5.1:1 on canvas
  static const line = Color(0xFFECE8F3); // hairline between cards; decorative
  static const lineStrong = Color(0xFFDDD8E8); // grips, drag handles
  static const outline = Color(0xFF8B8499); // 3.6:1 — borders of real inputs (WCAG 1.4.11)
  /// Cool paper, not lavender paper. The old #F8F6FC carried enough magenta
  /// that a white card looked warm beside it; this one is a single step toward
  /// blue-grey, which is what makes the cards read as *lifted* rather than
  /// merely lighter.
  static const canvas = Color(0xFFF4F5FA);
  /// The dark canvas. Also the label colour for pastel fills in dark mode,
  /// where white would only reach 3.5:1.
  static const night = Color(0xFF0B0C14);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceAlt = Color(0xFFFBFAFE);

  /// Semantic states — all ≥4.5:1 on their own tint.
  static const success = Color(0xFF1C7350);
  static const successSurface = Color(0xFFE7F5EF);
  static const warning = Color(0xFF8A4E0C);
  static const warningSurface = Color(0xFFFFF4E8);
  static const danger = Color(0xFFA8322A);
  static const dangerSurface = Color(0xFFFDEDEB);

  /// "Unread" accent. A 4×52 bar is a graphic, not text, so it only needs 3:1
  /// (WCAG 1.4.11) — the darker [warning] brown reads as a stain at this size
  /// and buries the one state that should jump out of the list. 3.4:1 on white.
  static const amber = Color(0xFFD2761E);
  static const amberSurface = Color(0xFFFFF3E4);
  static const amberInk = Color(0xFF7A4410); // 7.3:1 on amberSurface
  static const amberDeep = Color(0xFFB35F12); // 4.7:1 with white — the unread chip

  /// Translucent helpers (avoid scattering `withValues` magic numbers).
  static Color scrim([double alpha = .20]) => ink.withValues(alpha: alpha);
  static const onBrand = Color(0xEBFFFFFF); // 92% white on brand600
  static const onBrandSoft = Color(0xB8FFFFFF);

  /// The one place a gradient is allowed: the "next reminder" hero card.
  /// Three bands by hour of day, so the card reads as "morning" or "late
  /// night" without any extra chrome. All three hold white text at 5:1 or
  /// better, which is why nothing else had to change when they were added.
  static const heroTop = Color(0xFF6A4AF0);
  static const heroBottom = Color(0xFF4A2BC4);
  static const heroDawn = <Color>[Color(0xFF6E4BE6), Color(0xFFC2456F)];
  static const heroDay = <Color>[heroTop, heroBottom];
  static const heroNight = <Color>[Color(0xFF332F7A), Color(0xFF1A1F52)];

  /// 05:00–10:00 dawn, 10:00–19:00 day, the rest night. The day band runs to
  /// 19:00 because 18:00 under a night gradient read as midnight on the phone.
  static List<Color> heroGradientFor(int hour) =>
    hour >= 5 && hour < 10 ? heroDawn : hour >= 10 && hour < 19 ? heroDay : heroNight;

  /// A single low-opacity brand wash behind the first screen. Painted once into
  /// its own layer, so it costs one fill — not one per scrolling frame.
  static const glowCore = Color(0x1C7252F6); // brand500 @ 11%
  static const glowEdge = Color(0x007252F6);

  /// Top-edge sheen inside the hero card, replacing the frosted panel that was
  /// dropped for frame-time reasons.
  static const heroSheen = Color(0x26FFFFFF); // 15% white
  static const heroSheenEnd = Color(0x00FFFFFF);
}

/// Four complete brand ramps. Violet is the shipped identity; the other three
/// are alternatives picked in 设置 → 外观与主题. A ramp carries its own hero
/// gradient stops, so the "next reminder" card never ends up blue on a violet
/// page.
///
/// The values are deliberately the darker end of each hue: `c500` fills a
/// button that carries white text, and every ramp is asserted in
/// `test/ui_system_test.dart` (500 on white ≥4.5:1, 700 on white ≥7:1, and in
/// dark mode 500 on the page ≥4.5:1).
enum MemoAccent {
  violet('星紫'), indigo('靛蓝'), teal('青碧'), ember('赭橙'),
  sakura('樱绯'), sky('晴空'), matcha('竹青'), plum('暮梅');

  const MemoAccent(this.label);
  final String label;
}

@immutable
class MemoBrand {
  final Color c50, c100, c200, c400, c500, c600, c700, c800;

  /// Second stop of the morning gradient: a warm turn, so dawn does not read
  /// as midday.
  final Color dawn;
  final Color nightTop, nightBottom;

  const MemoBrand({
    required this.c50, required this.c100, required this.c200, required this.c400,
    required this.c500, required this.c600, required this.c700, required this.c800,
    required this.dawn, required this.nightTop, required this.nightBottom,
  });

  /// 500 → 700, not 600 → 800. The deeper pair made the card read as a slab
  /// on the cooler canvas; 500 is still ≥4.5:1 against white (asserted in
  /// `ui_system_test`), so the card can carry the accent at full strength
  /// instead of at 70% of it.
  List<Color> get gradientDay => [c500, c700];
  List<Color> get gradientDawn => [c500, dawn];
  List<Color> get gradientNight => [nightTop, nightBottom];
}

const brandVioletLight = MemoBrand(
  c50: Color(0xFFF7F4FF), c100: Color(0xFFF0ECFF), c200: Color(0xFFDDD2FF), c400: Color(0xFF8E6BF5),
  c500: Color(0xFF7252F6), c600: Color(0xFF5B3FD9), c700: Color(0xFF5334CC), c800: Color(0xFF3E2699),
  dawn: Color(0xFF9E3FD6), nightTop: Color(0xFF4A3AA8), nightBottom: Color(0xFF241A63));

const brandIndigoLight = MemoBrand(
  c50: Color(0xFFF1F4FF), c100: Color(0xFFE5EAFF), c200: Color(0xFFC9D4FE), c400: Color(0xFF6B87F5),
  c500: Color(0xFF4468E8), c600: Color(0xFF3253CC), c700: Color(0xFF2A45A8), c800: Color(0xFF1D3178),
  dawn: Color(0xFF634AE0), nightTop: Color(0xFF26305E), nightBottom: Color(0xFF161C3C));

const brandTealLight = MemoBrand(
  c50: Color(0xFFEDFAF6), c100: Color(0xFFDCF5EE), c200: Color(0xFFB7E7DA), c400: Color(0xFF3FA890),
  c500: Color(0xFF1A8168), c600: Color(0xFF146D59), c700: Color(0xFF105B4A), c800: Color(0xFF0A4033),
  dawn: Color(0xFF176E8E), nightTop: Color(0xFF1B3A36), nightBottom: Color(0xFF0F2220));

const brandEmberLight = MemoBrand(
  c50: Color(0xFFFFF7EF), c100: Color(0xFFFFEEDD), c200: Color(0xFFFFD6B2), c400: Color(0xFFD08340),
  c500: Color(0xFFB25C12), c600: Color(0xFF9E4F0F), c700: Color(0xFF83400B), c800: Color(0xFF5E2E07),
  dawn: Color(0xFFBA3F4A), nightTop: Color(0xFF3A2A1E), nightBottom: Color(0xFF1F1710));

const brandSakuraLight = MemoBrand(
  c50: Color(0xFFFFF3F7), c100: Color(0xFFFFE4EE), c200: Color(0xFFFFC7DC), c400: Color(0xFFE06B97),
  c500: Color(0xFFBF3668), c600: Color(0xFFA32856), c700: Color(0xFF8C1D48), c800: Color(0xFF631232),
  dawn: Color(0xFF9B3E8E), nightTop: Color(0xFF4F223D), nightBottom: Color(0xFF2A1221));

const brandSkyLight = MemoBrand(
  c50: Color(0xFFEFF7FF), c100: Color(0xFFDFEEFF), c200: Color(0xFFBDDFFF), c400: Color(0xFF4E9AF2),
  c500: Color(0xFF1B6EC9), c600: Color(0xFF1459A8), c700: Color(0xFF0E498D), c800: Color(0xFF093263),
  dawn: Color(0xFF3E57D4), nightTop: Color(0xFF1B3666), nightBottom: Color(0xFF102040));

const brandMatchaLight = MemoBrand(
  c50: Color(0xFFF1F9F1), c100: Color(0xFFE2F2E2), c200: Color(0xFFC2E3C2), c400: Color(0xFF5AA35A),
  c500: Color(0xFF367836), c600: Color(0xFF2A632A), c700: Color(0xFF225222), c800: Color(0xFF163816),
  dawn: Color(0xFF1B7363), nightTop: Color(0xFF1F3B24), nightBottom: Color(0xFF112214));

const brandPlumLight = MemoBrand(
  c50: Color(0xFFFAF2FA), c100: Color(0xFFF2E3F4), c200: Color(0xFFE1C4E6), c400: Color(0xFFB56BC2),
  c500: Color(0xFF91389E), c600: Color(0xFF7B2B87), c700: Color(0xFF682173), c800: Color(0xFF491552),
  dawn: Color(0xFF6846BF), nightTop: Color(0xFF44224D), nightBottom: Color(0xFF24122B));

/// Dark ramps are not the light ones inverted: 500 gets lighter so it can carry
/// the page colour as label text, and 200 is a deep tint rather than a pastel.
const brandVioletDark = MemoBrand(
  c50: Color(0xFF1F1A2E), c100: Color(0xFF2A2340), c200: Color(0xFF3B3160), c400: Color(0xFF9B82FF),
  c500: Color(0xFF8C74FF), c600: Color(0xFFA18CFF), c700: Color(0xFFC3B6FF), c800: Color(0xFFDFD7FF),
  dawn: Color(0xFF9E3FD6), nightTop: Color(0xFF4A3AA8), nightBottom: Color(0xFF241A63));

const brandIndigoDark = MemoBrand(
  c50: Color(0xFF1A1F33), c100: Color(0xFF232B45), c200: Color(0xFF333F6B), c400: Color(0xFF8BA0FF),
  c500: Color(0xFF7D93FF), c600: Color(0xFF9AABFF), c700: Color(0xFFBFC9FF), c800: Color(0xFFDFE4FF),
  dawn: Color(0xFF634AE0), nightTop: Color(0xFF26305E), nightBottom: Color(0xFF161C3C));

const brandTealDark = MemoBrand(
  c50: Color(0xFF14241F), c100: Color(0xFF1B2E28), c200: Color(0xFF274740), c400: Color(0xFF5FCBB2),
  c500: Color(0xFF4FBFA5), c600: Color(0xFF6BD0B8), c700: Color(0xFF9BE0CF), c800: Color(0xFFC8F0E4),
  dawn: Color(0xFF176E8E), nightTop: Color(0xFF1B3A36), nightBottom: Color(0xFF0F2220));

const brandEmberDark = MemoBrand(
  c50: Color(0xFF2A1E14), c100: Color(0xFF33261A), c200: Color(0xFF4A3722), c400: Color(0xFFE09A57),
  c500: Color(0xFFD98A45), c600: Color(0xFFEBA468), c700: Color(0xFFF5C599), c800: Color(0xFFFBE0C4),
  dawn: Color(0xFFBA3F4A), nightTop: Color(0xFF3A2A1E), nightBottom: Color(0xFF1F1710));

const brandSakuraDark = MemoBrand(
  c50: Color(0xFF291822), c100: Color(0xFF361F2D), c200: Color(0xFF4F2D42), c400: Color(0xFFF28FB4),
  c500: Color(0xFFEC7EA8), c600: Color(0xFFF499BC), c700: Color(0xFFF8BDD4), c800: Color(0xFFFCDCE8),
  dawn: Color(0xFF9B3E8E), nightTop: Color(0xFF4F223D), nightBottom: Color(0xFF2A1221));

const brandSkyDark = MemoBrand(
  c50: Color(0xFF142030), c100: Color(0xFF1B2B40), c200: Color(0xFF273E5C), c400: Color(0xFF78B6FF),
  c500: Color(0xFF66ACFF), c600: Color(0xFF85BDFF), c700: Color(0xFFB5D7FF), c800: Color(0xFFD9EAFF),
  dawn: Color(0xFF3E57D4), nightTop: Color(0xFF1B3666), nightBottom: Color(0xFF102040));

const brandMatchaDark = MemoBrand(
  c50: Color(0xFF162418), c100: Color(0xFF1E3021), c200: Color(0xFF2B4530), c400: Color(0xFF84C984),
  c500: Color(0xFF74BF74), c600: Color(0xFF8FD18F), c700: Color(0xFFB6E3B6), c800: Color(0xFFD8F2D8),
  dawn: Color(0xFF1B7363), nightTop: Color(0xFF1F3B24), nightBottom: Color(0xFF112214));

const brandPlumDark = MemoBrand(
  c50: Color(0xFF241829), c100: Color(0xFF302038), c200: Color(0xFF462E52), c400: Color(0xFFD48CE0),
  c500: Color(0xFFCA7CD8), c600: Color(0xFFDA96E6), c700: Color(0xFFE8BEF0), c800: Color(0xFFF4DCF8),
  dawn: Color(0xFF6846BF), nightTop: Color(0xFF44224D), nightBottom: Color(0xFF24122B));

const brandLightRamps = <MemoAccent, MemoBrand>{
  MemoAccent.violet: brandVioletLight,
  MemoAccent.indigo: brandIndigoLight,
  MemoAccent.teal: brandTealLight,
  MemoAccent.ember: brandEmberLight,
  MemoAccent.sakura: brandSakuraLight,
  MemoAccent.sky: brandSkyLight,
  MemoAccent.matcha: brandMatchaLight,
  MemoAccent.plum: brandPlumLight,
};

const brandDarkRamps = <MemoAccent, MemoBrand>{
  MemoAccent.violet: brandVioletDark,
  MemoAccent.indigo: brandIndigoDark,
  MemoAccent.teal: brandTealDark,
  MemoAccent.ember: brandEmberDark,
  MemoAccent.sakura: brandSakuraDark,
  MemoAccent.sky: brandSkyDark,
  MemoAccent.matcha: brandMatchaDark,
  MemoAccent.plum: brandPlumDark,
};

MemoBrand brandFor(MemoAccent accent, Brightness brightness) =>
  (brightness == Brightness.dark ? brandDarkRamps : brandLightRamps)[accent]!;

/// Whichever of white / [MemoColor.night] reads better on [swatch]. Light-mode
/// 500s are dark enough for white; dark-mode 500s are pastel and need the near
/// black. Picking the larger ratio instead of hard-coding per theme keeps this
/// correct if a ramp is retuned later.
Color inkOn(Color swatch) {
  final luminance = swatch.computeLuminance();
  final white = 1.05 / (luminance + .05);
  final night = (luminance + .05) / (MemoColor.night.computeLuminance() + .05);
  return white >= night ? Colors.white : MemoColor.night;
}

  /// Eight steps, no free-form font sizes. Line heights are pre-baked so text
/// never relies on the default 1.2 that makes Chinese paragraphs look cramped.
///
/// **Three weights, no more.** 400 body, 500 emphasis, 600 headings. The old
/// scale ran w800 on five levels of the same screen, so "bold" stopped meaning
/// anything and every paragraph read as a headline. Weight is a hierarchy
/// signal; spending it everywhere removes the hierarchy.
///
/// **No negative tracking on Chinese.** Latin can take -0.4px at 30px, Han
/// glyphs cannot: their strokes start touching and a bold face turns into a
/// slab. Only the tabular time keeps a little, because digits are narrow.
abstract final class MemoText {
  static const display = TextStyle(fontSize: 30, height: 1.24, fontWeight: FontWeight.w600, color: MemoColor.ink);
  static const title = TextStyle(fontSize: 21, height: 1.3, fontWeight: FontWeight.w600, color: MemoColor.ink);
  static const headline = TextStyle(fontSize: 17, height: 1.45, fontWeight: FontWeight.w500, color: MemoColor.ink);
  static const subtitle = TextStyle(fontSize: 15, height: 1.5, fontWeight: FontWeight.w500, color: MemoColor.ink);
  static const body = TextStyle(fontSize: 14, height: 1.62, color: MemoColor.ink);
  static const label = TextStyle(fontSize: 13, height: 1.5, fontWeight: FontWeight.w500, color: MemoColor.inkSoft);
  static const caption = TextStyle(fontSize: 12, height: 1.5, color: MemoColor.muted);
  static const overline = TextStyle(fontSize: 12, height: 1.3, fontWeight: FontWeight.w600, color: MemoColor.muted);

  /// Buttons: no baked-in colour, so `foregroundColor` from the theme wins.
  static const button = TextStyle(fontSize: 15, height: 1.4, fontWeight: FontWeight.w500);

  /// The two display numbers. Big enough that the time reads before the text,
  /// which is what makes a list of reminders scannable rather than readable.
  static const heroTime = TextStyle(fontSize: 34, height: 1.08, letterSpacing: -.6,
    fontWeight: FontWeight.w600, color: Color(0xFFFFFFFF), fontFeatures: tabular);
  static const cardTime = TextStyle(fontSize: 21, height: 1.14, letterSpacing: -.2,
    fontWeight: FontWeight.w600, color: MemoColor.ink, fontFeatures: tabular);

  /// Card title: one step above [subtitle], so the clock and the text are not
  /// competing at almost the same size.
  static const cardTitle = TextStyle(fontSize: 15.5, height: 1.5, fontWeight: FontWeight.w500, color: MemoColor.ink);
  static const heroTitle = TextStyle(fontSize: 17, height: 1.45, fontWeight: FontWeight.w500, color: Color(0xFFFFFFFF));

  /// Numbers that must not jitter (countdowns, clocks, dates).
  static const tabular = <FontFeature>[FontFeature.tabularFigures()];
}

/// Five radii. Anything outside this set is a bug, not a preference.
abstract final class MemoRadius {
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 18.0;
  static const xl = 22.0;
  /// 28, not 26. At 26 a full-width card on a 393dp screen still reads as a
  /// rounded rectangle; 28 is the point where the corner stops being a corner
  /// and becomes a curve — the shape the whole card language is borrowing.
  static const xxl = 28.0;
  static const pill = 999.0;
}

/// 4pt spacing scale.
abstract final class MemoSpace {
  static const xxs = 2.0;
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;

  /// Standard page inset. Every scroll view uses it so edges line up.
  static const page = EdgeInsets.symmetric(horizontal: 20);
}

/// Three elevations. Shadows are tinted ink, never pure black.
///
/// Two shadows per level: a tight contact shadow that grounds the card and a
/// wide, very faint one that lifts it. A single 14px blur reads as a border
/// smudge; the pair is what the eye interprets as height.
abstract final class MemoShadow {
  static const card = <BoxShadow>[
    BoxShadow(color: Color(0x072A2E50), blurRadius: 24, offset: Offset(0, 10)),
    BoxShadow(color: Color(0x052A2E50), blurRadius: 6, offset: Offset(0, 2)),
  ];
  static const float = <BoxShadow>[
    BoxShadow(color: Color(0x142A2E50), blurRadius: 30, offset: Offset(0, 12)),
    BoxShadow(color: Color(0x082A2E50), blurRadius: 8, offset: Offset(0, 3)),
  ];
  static const sheet = <BoxShadow>[BoxShadow(color: Color(0x240E0824), blurRadius: 40, offset: Offset(0, 18))];

  /// A 42dp disc does not need the card's 24px halo — at that size the halo
  /// reads as a smudge around the circle. One short contact shadow is enough
  /// to lift it off the page.
  static const disc = <BoxShadow>[BoxShadow(color: Color(0x0C2A2E50), blurRadius: 12, offset: Offset(0, 4))];

  /// Brand-tinted lift under the hero card, so it reads as lit rather than cut
  /// out. Takes the colour from the active ramp: a violet shadow under a teal
  /// card looked like a bruise.
  ///
  /// The alpha went up with the radius: on the cooler canvas a 22px/15% halo
  /// disappeared, and the card is the one object that is allowed to glow.
  static List<BoxShadow> heroFor(Color brand600) =>
    [BoxShadow(color: brand600.withValues(alpha: .26), blurRadius: 30, offset: const Offset(0, 14))];


  /// Pressed card: the shadow tightens as the card dips, so the finger gets a
  /// second, cheaper signal on top of the ripple.
  static const press = <BoxShadow>[BoxShadow(color: Color(0x0A0E0824), blurRadius: 5, offset: Offset(0, 1))];
}

/// Motion budget: everything is a one-shot response to input. Nothing loops.
///
/// The rule that keeps the frame budget intact: an animation may only run while
/// the user is touching the screen or while content is entering for the first
/// time. No `repeat()`, no idle pulse, no looping shimmer.
abstract final class MemoMotion {
  static const fast = Duration(milliseconds: 140);
  static const base = Duration(milliseconds: 200);
  static const curve = Curves.easeOutCubic;

  /// A touch longer than the old 110ms, with a deeper 2.8% dip. The scale is
  /// implicit, so it settles the moment the finger lifts; the extra 10ms is
  /// what makes it read as "the surface gave way" instead of a flicker.
  static const pressFast = Duration(milliseconds: 75);
  static const press = Duration(milliseconds: 120);
  static const toastOut = Duration(milliseconds: 160);
  static const pressScale = 0.972;

  /// First-paint entrance. 320ms was measured against the iOS feel: long
  /// enough to see the drift, short enough that nobody waits for the list.
  /// Stagger is 36ms per item — the old 85ms made the sixth card land at
  /// 425ms, which is exactly the pause that felt like lag.
  static const enter = Duration(milliseconds: 320);
  static const enterStep = 0.1125; // 36ms of 320ms, in controller units
  static const enterSpan = 0.55; // how much of the timeline one item takes
  static const enterShift = 12.0; // px an item travels while fading in
  static const enterScale = 0.992; // grows the last 0.8% as it lands
  static const enterMaxItems = 6; // past this, items appear without delay

  /// Bottom sheets: ~260ms up, 200ms down. The default 300/250 with
  /// `easeInOut` reads as a drawer; the shorter asymmetric pair reads as a
  /// surface the finger threw.
  static const sheet = Duration(milliseconds: 260);
  static const sheetOut = Duration(milliseconds: 200);

  /// A number swapping places (the hero clock when the next reminder changes,
  /// the countdown in voice capture). Short enough that it never blocks a tap.
  static const number = Duration(milliseconds: 180);
}

/// Rotates a neutral surface onto the accent's hue without touching its
/// lightness or saturation.
///
/// The three surfaces used to be fixed, so picking 青碧 left a violet cast in
/// the page and a violet `surfaceAlt` sheet under a green hero card — two hues
/// fighting on one screen. Re-hueing keeps the *weight* of the surface where it
/// was (ratio(surface, canvas) is unchanged, which is what the guard in
/// `ui_system_test` checks) and only moves the cast. White cards stay white
/// because their saturation is zero, which is the behaviour we want in light
/// mode: tinted page, clean card.
Color _rehue(Color base, Color accent) {
  final hsl = HSLColor.fromColor(base);
  if (hsl.saturation < .04) return base;
  return hsl.withHue(HSLColor.fromColor(accent).hue).toColor();
}

/// Semantic colours, split from the raw palette so a widget never reads a
/// hex value directly. [light] and [dark] are the only two instances the app
/// ships; anything else is a one-off that will drift.
@immutable
class MemoPalette {
  /// Three surfaces, not two. `canvas` is the page, `surface` is a resting card,
  /// `surfaceAlt` is something lifted off the page (sheets, menus, the selected
  /// swatch frame). In dark mode the three are only ~4% apart in luminance —
  /// enough to read as layers, not enough to glow.
  final Color surface, surfaceAlt, canvas;
  final Color ink, inkSoft, muted, line, lineStrong, outline;
  final Color brand50, brand100, brand200, brand400, brand500, brand600, brand700, brand800;
  final Color onBrand, onBrandSoft, amber, amberSurface, amberInk, amberDeep;
  final Color danger, dangerSurface, success, successSurface, warning, warningSurface;

  /// The ramp this palette was built from. Kept as one object so the hero card
  /// can pick its gradient stops from the same hue as the accent.
  final MemoBrand brand;

  /// The ramp the hero *card* is painted with. Same accent, always the deep
  /// stops — the card carries white type in both themes, so borrowing the dark
  /// theme's pastel 500/600 (which exist to be read *on* a dark page) turned
  /// the card into a pale mint slab with a white 34px clock on it.
  final MemoBrand cardBrand;

  final MemoAccent accent;

  const MemoPalette({
    required this.surface, required this.canvas, required this.ink, required this.inkSoft,
    required this.muted, required this.line, required this.lineStrong, required this.outline,
    required this.brand50, required this.brand100, required this.brand200, required this.brand400,
    required this.brand500, required this.brand600, required this.brand700, required this.brand800,
    required this.onBrand, required this.onBrandSoft, required this.amber, required this.amberSurface,
    required this.amberInk, required this.amberDeep, required this.danger, required this.dangerSurface,
    required this.success, required this.successSurface,
    required this.warning, required this.warningSurface,
    this.surfaceAlt = MemoColor.surfaceAlt,
    this.brand = brandVioletLight, this.cardBrand = brandVioletLight,
    this.accent = MemoAccent.violet,
  });

  /// Same neutrals and semantics, different accent. Used by the appearance
  /// setting; the two const instances below stay the defaults so existing test
  /// assertions keep meaning.
  ///
  /// The three surfaces follow the accent's hue, not just the brand ramp: a
  /// green hero card over a violet page was the one place the four accents
  /// still looked like a reskin rather than a theme.
  MemoPalette withBrand(MemoAccent accent, Brightness brightness) {
    final b = brandFor(accent, brightness);
    final hue = b.c500;
    return MemoPalette(
      surface: _rehue(surface, hue), surfaceAlt: _rehue(surfaceAlt, hue),
      canvas: _rehue(canvas, hue), ink: ink, inkSoft: inkSoft,
      muted: muted, line: line, lineStrong: lineStrong, outline: outline,
      brand50: b.c50, brand100: b.c100, brand200: b.c200, brand400: b.c400,
      brand500: b.c500, brand600: b.c600, brand700: b.c700, brand800: b.c800,
      onBrand: onBrand, onBrandSoft: onBrandSoft, amber: amber, amberSurface: amberSurface,
      amberInk: amberInk, amberDeep: amberDeep, danger: danger, dangerSurface: dangerSurface,
      success: success, successSurface: successSurface,
      warning: warning, warningSurface: warningSurface,
      brand: b, cardBrand: brandFor(accent, Brightness.light), accent: accent);
  }

  /// Content-based palette for a single reminder sheet; semantic status colours
  /// stay stable. Roles are generated offline with Google Material Color Utilities.
  MemoPalette withArtRoles(Map<String, String> roles) {
    Color role(String name) => Color(int.parse('ff${roles[name]!.substring(1)}', radix: 16));
    final surface = role('surface'), primary = role('primary'), container = role('primaryContainer');
    Color tint(double opacity) => Color.alphaBlend(container.withValues(alpha: opacity), surface);
    return MemoPalette(surface: surface, surfaceAlt: tint(.10), canvas: role('background'),
      ink: role('onSurface'), inkSoft: role('onSurface'), muted: role('onSurfaceVariant'),
      line: role('outlineVariant'), lineStrong: role('outline'), outline: role('outline'),
      brand50: tint(.44), brand100: tint(.65), brand200: container, brand400: primary,
      brand500: primary, brand600: primary, brand700: role('onPrimaryContainer'), brand800: role('onPrimaryContainer'),
      onBrand: role('onPrimary'), onBrandSoft: role('onPrimaryContainer'),
      amber: amber, amberSurface: amberSurface, amberInk: amberInk, amberDeep: amberDeep,
      danger: danger, dangerSurface: dangerSurface, success: success, successSurface: successSurface,
      warning: warning, warningSurface: warningSurface, brand: brand, cardBrand: cardBrand, accent: accent);
  }

  /// 05–10 dawn, 10–17 day, otherwise night. Same three-band idea as before, but
  /// the stops now come from [cardBrand], not [brand]: the card is a dark
  /// surface in both themes and every label on it is white.
  List<Color> heroGradientFor(int hour) => hour >= 5 && hour < 10
    ? cardBrand.gradientDawn : hour >= 10 && hour < 19 ? cardBrand.gradientDay : cardBrand.gradientNight;

  static const light = MemoPalette(
    surface: MemoColor.surface, surfaceAlt: MemoColor.surfaceAlt, canvas: MemoColor.canvas,
    ink: MemoColor.ink,
    inkSoft: MemoColor.inkSoft, muted: MemoColor.muted, line: MemoColor.line,
    lineStrong: MemoColor.lineStrong, outline: MemoColor.outline,
    brand50: MemoColor.brand50, brand100: MemoColor.brand100, brand200: MemoColor.brand200,
    brand400: MemoColor.brand400, brand500: MemoColor.brand500, brand600: MemoColor.brand600,
    brand700: MemoColor.brand700, brand800: MemoColor.brand800,
    onBrand: MemoColor.onBrand, onBrandSoft: MemoColor.onBrandSoft,
    amber: MemoColor.amber, amberSurface: MemoColor.amberSurface, amberInk: MemoColor.amberInk,
    amberDeep: MemoColor.amberDeep, danger: MemoColor.danger, dangerSurface: MemoColor.dangerSurface,
    success: MemoColor.success, successSurface: MemoColor.successSurface,
    warning: MemoColor.warning, warningSurface: MemoColor.warningSurface,
  );

  /// Not an inverted light theme: three near-black surfaces with a cool cast
  /// (#0B0C14 page → #181A28 card → #23263A lifted) so the brand does not turn
  /// grey at night, and every text colour clears 4.5:1 against its own surface:
  /// ink 15.0:1, muted 7.4:1, outline 6.4:1 on [surface].
  ///
  /// `ink` used to be #F3EFFA. Dropping four percent of its luminance keeps it
  /// above AAA (15:1) while taking the glare off long paragraphs at 2 a.m.
  static const dark = MemoPalette(
    surface: Color(0xFF181A28), surfaceAlt: Color(0xFF23263A), canvas: MemoColor.night,
    ink: Color(0xFFECEEF7),
    inkSoft: Color(0xFFD6D9E8), muted: Color(0xFFA2A6BB), line: Color(0xFF2E3146),
    lineStrong: Color(0xFF3B3F57), outline: Color(0xFF8F93AA),
    brand50: Color(0xFF1F1A2E), brand100: Color(0xFF2A2340), brand200: Color(0xFF3B3160),
    brand400: Color(0xFF9B82FF), brand500: Color(0xFF8C74FF), brand600: Color(0xFFA18CFF),
    brand700: Color(0xFFC3B6FF), brand800: Color(0xFFDFD7FF),
    onBrand: Color(0xEBFFFFFF), onBrandSoft: Color(0xB8FFFFFF),
    amber: Color(0xFFF0A34F), amberSurface: Color(0xFF35240F), amberInk: Color(0xFFFFD9AC),
    amberDeep: Color(0xFFC9761D), danger: Color(0xFFFF8B80), dangerSurface: Color(0xFF3A1D1B),
    success: Color(0xFF5FD39B), successSurface: Color(0xFF163024),
    warning: Color(0xFFF0B062), warningSurface: Color(0xFF35240F),
    brand: brandVioletDark,
  );

  /// Palette for a chosen accent. The light and dark bases stay const; only the
  /// ramp is swapped, so neutrals never drift between accents.
  static MemoPalette forAccent(MemoAccent accent, Brightness brightness) =>
    (brightness == Brightness.dark ? dark : light).withBrand(accent, brightness);
}

/// Type scale bound to a palette. Sizes and weights live here; colour comes
/// from the active [MemoPalette], which is why nothing in `lib/` hard-codes a
/// text colour any more.
@immutable
class MemoType {
  final MemoPalette c;
  const MemoType(this.c);

  /// The one serif in the app, and the reason the page reads as a masthead
  /// rather than a settings screen. A Song face at 34px carries its hierarchy
  /// through stroke contrast, so it can stay at w400 — a bold serif at this
  /// size would read as a shout.
  ///
  /// It is deliberately NOT used below 16px: at 13–15px the thin horizontals
  /// in a Song face drop under one physical pixel on a phone and the label
  /// turns to grey mush. Body, rows, buttons and settings stay on the system
  /// sans.
  static const serif = 'MemoSerif';

  TextStyle get display => TextStyle(fontFamily: serif, fontSize: 34, height: 1.2,
    fontWeight: FontWeight.w400, color: c.ink);
  /// 21px is where the serif starts carrying body-length text: a reminder's
  /// own note reads like a printed paragraph instead of a form field. Line
  /// height goes to 1.5 because serif ascenders need the room.
  TextStyle get title => TextStyle(fontFamily: serif, fontSize: 21, height: 1.5,
    fontWeight: FontWeight.w400, color: c.ink);
  TextStyle get headline => TextStyle(fontSize: 17, height: 1.45, fontWeight: FontWeight.w500, color: c.ink);
  TextStyle get subtitle => TextStyle(fontSize: 15, height: 1.5, fontWeight: FontWeight.w500, color: c.ink);
  TextStyle get body => TextStyle(fontSize: 14, height: 1.62, color: c.ink);
  TextStyle get label => TextStyle(fontSize: 13, height: 1.5, fontWeight: FontWeight.w500, color: c.inkSoft);
  TextStyle get caption => TextStyle(fontSize: 12, height: 1.5, color: c.muted);
  TextStyle get overline => TextStyle(fontSize: 12, height: 1.3, fontWeight: FontWeight.w600, color: c.muted);
  TextStyle get button => const TextStyle(fontSize: 15, height: 1.4, fontWeight: FontWeight.w500);
  TextStyle get cardTime => TextStyle(fontSize: 21, height: 1.14, letterSpacing: -.2,
    fontWeight: FontWeight.w600, color: c.ink, fontFeatures: MemoText.tabular);
  TextStyle get cardTitle => TextStyle(fontSize: 15.5, height: 1.5, fontWeight: FontWeight.w500, color: c.ink);

  /// Day-bucket label above a run of rows.
  ///
  /// The previous version pushed this all the way down to a decorative rule
  /// (caption + muted) to stop the pinned strip glowing on a dark screen. That
  /// was right while every row was a card and the cards carried the structure;
  /// now that rows are hairlines, the group header is the *only* thing saying
  /// where a day begins, so it comes back one step — to [inkSoft], not to ink.
  /// Weight stays at 500: a 12px Han glyph at w600 turns into a smudge.
  TextStyle get groupLabel => TextStyle(fontSize: 12, height: 1.2,
    fontWeight: FontWeight.w500, color: c.inkSoft);

  /// White on the hero gradient in both themes: the card is dark either way.
  TextStyle get heroTime => const TextStyle(fontSize: 34, height: 1.08, letterSpacing: -.6,
    fontWeight: FontWeight.w600, color: Color(0xFFFFFFFF), fontFeatures: MemoText.tabular);
  /// 19px serif is the smallest size where the face still reads as type and
  /// not as a texture, which is why the rows below it stay sans.
  TextStyle get heroTitle => const TextStyle(fontFamily: MemoType.serif, fontSize: 19, height: 1.45,
    fontWeight: FontWeight.w400, color: Color(0xFFFFFFFF));

  /// The detail sheet's clock. 34px in brand colour made the *time* the
  /// headline and pushed the reminder itself down to a subtitle; the time is an
  /// attribute of the thing, not the thing. It keeps tabular figures and the
  /// 600 weight (so it still scans as a clock) but drops to 24px and [muted].
  TextStyle get detailTime => TextStyle(fontSize: 24, height: 1.15, letterSpacing: -.3, fontWeight: FontWeight.w600, color: c.muted, fontFeatures: MemoText.tabular);

  /// What the reminder actually says, at 28px serif — one step above the list's
  /// 15.5px and clearly above [detailTime], which is the order the eye needs.
  TextStyle get detailTitle => TextStyle(fontFamily: MemoType.serif, fontSize: 28, height: 1.4,
    fontWeight: FontWeight.w400, color: c.ink);
}

/// Theme extension so a future dark theme can swap the whole palette without
/// touching a single widget. Widgets read it through [MemoTokens.of].
@immutable
class MemoTokens extends ThemeExtension<MemoTokens> {
  final MemoPalette colors;
  final MemoType text;

  const MemoTokens({required this.colors, required this.text});

  static const light = MemoTokens(colors: MemoPalette.light, text: MemoType(MemoPalette.light));
  static const dark = MemoTokens(colors: MemoPalette.dark, text: MemoType(MemoPalette.dark));

  /// Tokens for a chosen accent. Rebuilt on every theme change, which happens
  /// once per user action — not per frame.
  static MemoTokens forAccent(MemoAccent accent, Brightness brightness) {
    final palette = MemoPalette.forAccent(accent, brightness);
    return MemoTokens(colors: palette, text: MemoType(palette));
  }

  static MemoTokens of(BuildContext context) =>
    Theme.of(context).extension<MemoTokens>() ?? light;

  @override MemoTokens copyWith({MemoPalette? colors, MemoType? text}) =>
    MemoTokens(colors: colors ?? this.colors, text: text ?? this.text);

  @override MemoTokens lerp(ThemeExtension<MemoTokens>? other, double t) {
    if (other is! MemoTokens) return this;
    if (t < .5) return this;
    return other;
  }
}

/// `context.colors.ink` and `context.type.body` keep call sites short enough
/// that nobody reaches for a raw hex value again.
extension MemoThemeX on BuildContext {
  MemoPalette get colors => MemoTokens.of(this).colors;
  MemoType get text => MemoTokens.of(this).text;
}
