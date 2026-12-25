import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';

/// White rounded card, the basic container.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(
      horizontal: Gap.l,
      vertical: Gap.m,
    ),
    this.color = Palette.card,
    this.borderColor,
    this.onTap,
    this.radius = Radii.m,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: borderColor == null
          ? BorderSide.none
          : BorderSide(color: borderColor!, width: 2),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

enum ButtonTone { primary, outline }

/// Full-width pill button, at least 56 high; [big] for the one main action.
class AppButton extends StatelessWidget {
  const AppButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.tone = ButtonTone.primary,
    this.big = false,
    this.color = Palette.accent,
  });

  final String label;
  final VoidCallback? onPressed;
  final ButtonTone tone;
  final bool big;

  /// Fill or border; the countdown passes its own.
  final Color color;

  @override
  Widget build(BuildContext context) {
    final outline = tone == ButtonTone.outline;
    final off = onPressed == null;
    final fg = off
        ? Palette.muted
        : (outline ? Palette.text : Palette.onAccent);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: Size(double.infinity, big ? 64 : 56),
        backgroundColor: outline
            ? Colors.transparent
            : (off ? Palette.track : color),
        foregroundColor: fg,
        padding: const EdgeInsets.symmetric(vertical: Gap.s, horizontal: Gap.m),
        shape: StadiumBorder(
          side: outline
              ? BorderSide(color: off ? Palette.line : color, width: 2)
              : BorderSide.none,
        ),
      ),
      // The main actions stay on one line at any font size.
      child: big
          ? FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: AppText.heading(fg)),
            )
          : Text(label, textAlign: TextAlign.center, style: AppText.strong(fg)),
    );
  }
}

/// Small label on a tinted ground, e.g. "za 35 min".
class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.text,
    this.icon,
    this.color = Palette.accent,
    this.background = Palette.soft,
  });

  final String text;
  final IconData? icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: 6),
    decoration: ShapeDecoration(
      color: background,
      shape: const StadiumBorder(),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
        ],
        Flexible(child: Text(text, style: AppText.label(color))),
      ],
    ),
  );
}

/// One option to tap, 48 dp high. With [icon] it is an action ("+ Prysznic").
class ChoicePill extends StatelessWidget {
  const ChoicePill(
    this.label, {
    super.key,
    required this.onTap,
    this.selected = false,
    this.icon,
    this.tight = false,
  });

  final String label;
  final bool selected;
  final IconData? icon;
  final VoidCallback onTap;

  /// Shrinks to the space there is (seven weekdays in a row).
  final bool tight;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Palette.onAccent : Palette.text;
    final text = Text(label, style: AppText.label(fg));
    return Semantics(
      selected: icon == null ? selected : null,
      button: true,
      child: Material(
        color: selected ? Palette.accent : Palette.card,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? Palette.accent : Palette.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: minTap),
            padding: EdgeInsets.symmetric(horizontal: tight ? 2 : Gap.m),
            child: Row(
              mainAxisSize: tight ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: Palette.accent),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: tight
                      ? FittedBox(fit: BoxFit.scaleDown, child: text)
                      : text,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded progress bar.
class ProgressBar extends StatelessWidget {
  const ProgressBar(
    this.value, {
    super.key,
    this.color = Palette.accent,
    this.height = 6,
  });

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: LinearProgressIndicator(
      value: value.clamp(0.0, 1.0),
      minHeight: height,
      color: color,
      backgroundColor: Palette.track,
    ),
  );
}

/// Thin progress bar with a label above.
class Meter extends StatelessWidget {
  const Meter({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: AppText.caption(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      const SizedBox(height: Gap.xs),
      ProgressBar(value, color: color),
    ],
  );
}

/// Section header.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Gap.xl, bottom: Gap.s),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: AppText.strong(Palette.muted)),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Screen title with an optional small line above it.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.title, {super.key, this.over, this.trailing});

  final String title;
  final String? over;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (over != null) Text(over!, style: AppText.label()),
            Semantics(header: true, child: Text(title, style: AppText.title())),
          ],
        ),
      ),
      if (trailing != null) ...[const SizedBox(width: Gap.s), trailing!],
    ],
  );
}

/// A time that never wraps: shrinks when the font or the time is too big.
class BigTime extends StatelessWidget {
  const BigTime(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(text, style: style ?? AppText.clock(), maxLines: 1),
  );
}

/// "1 dzień" / "11 dni"
String daysWord(int n) => n == 1 ? '1 dzień' : '$n dni';

/// Points formatted like "1 240".
String pts(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return (n < 0 ? '-' : '') + b.toString();
}
