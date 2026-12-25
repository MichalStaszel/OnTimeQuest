import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';

/// Icon and colour of a block, keyed by the id stored in `Block.icon`.
const blockIcons = <String, (IconData, Color)>{
  'cup': (Icons.free_breakfast_outlined, Palette.apricot),
  'shower': (Icons.shower_outlined, Palette.sky),
  'iron': (Icons.iron_outlined, Palette.lilac),
  'shirt': (Icons.checkroom_outlined, Palette.lilac),
  'bus': (Icons.directions_bus_outlined, Palette.accent),
  'glass': (Icons.hourglass_empty, Palette.sun),
  'dumbbell': (Icons.fitness_center, Palette.apricot),
  'house': (Icons.home_outlined, Palette.sky),
  'flag': (Icons.flag_outlined, Palette.accent),
};

Color blockColor(String id) => (blockIcons[id] ?? blockIcons['glass']!).$2;

/// A block's icon on a tinted tile.
class BlockIcon extends StatelessWidget {
  const BlockIcon(this.id, {super.key, this.size = 40});

  final String id;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = blockIcons[id] ?? blockIcons['glass']!;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, size: size * 0.58, color: Palette.text),
    );
  }
}

/// Food and shop items.
const itemIcons = <String, (IconData, Color)>{
  'apple': (Icons.apple, Color(0xFFCC5F47)),
  'cookie': (Icons.cookie_outlined, Color(0xFFA9825F)),
  'hat': (Icons.ac_unit, Palette.sky),
  'plant': (Icons.local_florist_outlined, Palette.accent),
  'lamp': (Icons.light_outlined, Color(0xFFB07A10)),
};

class ItemIcon extends StatelessWidget {
  const ItemIcon(this.id, {super.key, this.size = 24});

  final String id;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = itemIcons[id]!;
    return Icon(icon, size: size, color: color);
  }
}
