import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import 'ui.dart';

/// Asks for a short text (mission name, set name).
///
/// The controller lives in a State so it is disposed only after the dialog's
/// exit animation ends. Disposing it when the Future completes crashes,
/// because the TextField is still on screen while the dialog fades out.
Future<String?> askText(
  BuildContext context, {
  required String title,
  String initial = '',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextDialog(title: title, initial: initial),
  );
}

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        onSubmitted: (v) => Navigator.pop(context, v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Anuluj'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('OK'),
        ),
      ],
    );
  }
}

/// Minutes stepper: − 25 min +, long-press steps by 5.
class MinutesStepper extends StatelessWidget {
  const MinutesStepper({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, int delta) => Material(
      color: Palette.soft,
      borderRadius: BorderRadius.circular(Radii.s),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.s),
        onTap: () => onChanged((value + delta).clamp(1, 600)),
        onLongPress: () => onChanged((value + delta * 5).clamp(1, 600)),
        child: SizedBox.square(
          dimension: minTap,
          child: Icon(icon, color: Palette.text),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Palette.card,
        borderRadius: BorderRadius.circular(Radii.m),
        border: Border.all(color: Palette.line),
      ),
      child: Row(
        children: [
          btn(Icons.remove, -1),
          Expanded(
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('$value min', style: AppText.numberL()),
                ),
                Text('czas trwania · przytrzymaj ±5', style: AppText.caption()),
              ],
            ),
          ),
          btn(Icons.add, 1),
        ],
      ),
    );
  }
}

Future<int?> askMinutes(
  BuildContext context, {
  required String title,
  required int initial,
}) {
  var value = initial;
  return showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(title),
        content: MinutesStepper(
          value: value,
          onChanged: (v) => setState(() => value = v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Anuluj'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, value),
            child: const Text('OK'),
          ),
        ],
      ),
    ),
  );
}

Future<bool> confirm(
  BuildContext context,
  String question, {
  String yes = 'Tak',
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(question),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Nie'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(yes, style: const TextStyle(color: Palette.late)),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// What an edit or deletion of a repeating mission applies to.
enum SeriesScope { one, all }

/// Asks "only this one or all?". Null when cancelled.
Future<SeriesScope?> askSeriesScope(
  BuildContext context, {
  required String question,
  required String one,
  required String all,
}) => showDialog<SeriesScope>(
  context: context,
  builder: (ctx) => AlertDialog(
    title: Text(question),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton(one, onPressed: () => Navigator.pop(ctx, SeriesScope.one)),
        const SizedBox(height: 10),
        AppButton(
          all,
          tone: ButtonTone.outline,
          onPressed: () => Navigator.pop(ctx, SeriesScope.all),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(ctx),
        child: const Text('Anuluj'),
      ),
    ],
  ),
);
