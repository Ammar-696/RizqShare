import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../models/food.dart';
import '../services/store.dart';
export 'package:material_ui/material_ui.dart';
export 'package:provider/provider.dart';
export '../models/food.dart';
export '../services/store.dart';

const green = Color(0xff047857),
    mint = Color(0xffa7f3d0),
    paper = Color(0xfff8faf9),
    ink = Color(0xff19332c);
const gap = SizedBox(height: 16);
Widget title(String s) => Text(
  s,
  style: const TextStyle(
    fontSize: 25,
    fontWeight: FontWeight.w800,
    letterSpacing: -.8,
  ),
);
Widget section(String label) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: Text(
    label,
    style: const TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      letterSpacing: -.4,
    ),
  ),
);

Widget badge(String s) {
  final (bg, fg) = switch (s) {
    'Claimed' => (const Color(0xffffefcf), const Color(0xff874500)),
    'Completed' => (const Color(0xffe0edff), const Color(0xff204e9f)),
    'Expired' => (const Color(0xffffe4e4), const Color(0xffa92323)),
    'Donor' ||
    'Recipient' ||
    'Available' ||
    'Verified charity' => (const Color(0xffd7f8e9), const Color(0xff056044)),
    _ => (const Color(0xffe9efed), ink),
  };
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      s,
      style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}

Widget emptyState(IconData icon, String label, String hint) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 12),
  child: Column(
    children: [
      CircleAvatar(
        radius: 28,
        backgroundColor: const Color(0xffdaf6ea),
        child: Icon(icon, color: green, size: 28),
      ),
      gap,
      Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      Text(hint, textAlign: TextAlign.center),
    ],
  ),
);

const foodIcons = [
  Icons.rice_bowl_outlined,
  Icons.bakery_dining_outlined,
  Icons.eco_outlined,
  Icons.inventory_2_outlined,
];

Widget photo(Food f, {double size = 86}) {
  final src = f.data['photo'];
  Widget icon() => Container(
    color: const [
      Color(0xffdcf5ea),
      Color(0xffffedd2),
      Color(0xffe6f3cf),
      Color(0xffe2edfb),
    ][categories.indexOf(f.data['category'])],
    alignment: Alignment.center,
    child: Icon(
      foodIcons[categories.indexOf(f.data['category'])],
      color: ink,
      size: size * .36,
    ),
  );
  Widget memoryPhoto() {
    try {
      return Image.memory(
        base64Decode(src),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => icon(),
      );
    } on FormatException {
      return icon();
    }
  }

  return ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: SizedBox(
      width: size > 100 ? double.infinity : size,
      height: size,
      child: src == null
          ? icon()
          : cloud && !spark
          ? Image.network(
              src,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => icon(),
            )
          : memoryPhoto(),
    ),
  );
}

Widget field(
  String label,
  TextEditingController ctrl, {
  ValueChanged<String>? onChanged,
  Widget? suffix,
  bool number = false,
  bool optional = false,
  int max = 100,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextFormField(
    controller: ctrl,
    onChanged: onChanged,
    keyboardType: number ? TextInputType.number : TextInputType.text,
    decoration: InputDecoration(labelText: label, suffixIcon: suffix),
    validator: (v) {
      final s = v!.trim();
      if (!optional && s.isEmpty) return 'Required';
      if (s.length > max) return 'Use up to $max characters';
      if (number && ((int.tryParse(s) ?? 0) < 1 || int.parse(s) > 9999))
        return 'Enter 1 to 9999';
      return null;
    },
  ),
);

class ActionButton extends StatefulWidget {
  final String label;
  final Future<void> Function() run;
  const ActionButton(this.label, this.run, {super.key});
  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  bool busy = false;
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy
        ? null
        : () async {
            setState(() => busy = true);
            try {
              await widget.run();
            } catch (e) {
              message(friendlyError(e));
            } finally {
              if (mounted) setState(() => busy = false);
            }
          },
    child: busy
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Text(widget.label),
  );
}

Future<void> open(BuildContext c, Widget page) async {
  await Navigator.push(c, MaterialPageRoute(builder: (_) => page));
}

class SafetyGuide extends StatelessWidget {
  const SafetyGuide({super.key});
  @override
  Widget build(BuildContext context) => const ExpansionTile(
    tilePadding: EdgeInsets.zero,
    leading: Icon(Icons.health_and_safety_outlined),
    title: Text('Food safety guidelines'),
    childrenPadding: EdgeInsets.only(bottom: 16),
    children: [
      Text(
        'Wash hands and containers. Separate raw ingredients from cooked food. Cook thoroughly and use safe water.',
      ),
      gap,
      Text(
        'Keep cold food below 5\u00b0C and hot food above 60\u00b0C. Do not leave cooked food at room temperature for more than two hours. The pickup timer cannot guarantee safety.',
      ),
      gap,
      Text(
        'List ingredients and allergens. Ask about storage and allergens before accepting food. If unsure, decline the pickup.',
      ),
      gap,
      Text('Source: WHO - Five keys to safer food'),
    ],
  );
}
