import 'package:flutter/material.dart';

import '../theme.dart';

/// Clavier virtuel tactile pour flutter-pi (pas de clavier OS).
/// S’affiche dès qu’un [TextField] prend le focus.
class SoftKeyboardHost extends StatefulWidget {
  const SoftKeyboardHost({super.key, required this.child});

  final Widget child;

  @override
  State<SoftKeyboardHost> createState() => _SoftKeyboardHostState();
}

class _SoftKeyboardHostState extends State<SoftKeyboardHost> {
  bool _visible = false;
  bool _shift = false;
  bool _symbols = false;
  EditableTextState? _anchor;
  final GlobalKey _keyboardKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusChange);
    super.dispose();
  }

  void _onFocusChange() {
    final editable = _editable();
    if (editable != null) {
      _anchor = editable;
      if (!_visible) {
        setState(() => _visible = true);
      }
      return;
    }
    // Ne ferme pas si le focus part à cause d’un tap sur le clavier.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_editable() != null) return;
      if (_pointerOverKeyboard()) return;
      if (_visible) {
        setState(() {
          _visible = false;
          _shift = false;
          _symbols = false;
          _anchor = null;
        });
      }
    });
  }

  bool _pointerOverKeyboard() {
    final ctx = _keyboardKey.currentContext;
    if (ctx == null) return false;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    // Si le focus a été perdu pendant un tap clavier, on garde ouvert.
    return _visible;
  }

  EditableTextState? _editable() {
    final focus = FocusManager.instance.primaryFocus;
    final ctx = focus?.context;
    if (ctx == null) return null;
    return ctx.findAncestorStateOfType<EditableTextState>();
  }

  EditableTextState? _target() => _editable() ?? _anchor;

  void _insert(String text) {
    final editable = _target();
    if (editable == null || text.isEmpty) return;
    // Remet le focus sur le champ si un tap l’a volé.
    editable.requestKeyboard();
    final value = editable.textEditingValue;
    final sel = value.selection;
    final start = sel.isValid ? sel.start : value.text.length;
    final end = sel.isValid ? sel.end : value.text.length;
    final safeStart = start.clamp(0, value.text.length);
    final safeEnd = end.clamp(0, value.text.length);
    final newText = value.text.replaceRange(safeStart, safeEnd, text);
    editable.userUpdateTextEditingValue(
      TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: safeStart + text.length),
        composing: TextRange.empty,
      ),
      SelectionChangedCause.keyboard,
    );
    if (_shift) setState(() => _shift = false);
  }

  void _backspace() {
    final editable = _target();
    if (editable == null) return;
    editable.requestKeyboard();
    final value = editable.textEditingValue;
    final sel = value.selection;
    if (!sel.isValid) return;
    if (!sel.isCollapsed) {
      final newText = value.text.replaceRange(sel.start, sel.end, '');
      editable.userUpdateTextEditingValue(
        TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: sel.start),
          composing: TextRange.empty,
        ),
        SelectionChangedCause.keyboard,
      );
      return;
    }
    if (sel.start <= 0) return;
    final newText = value.text.replaceRange(sel.start - 1, sel.start, '');
    editable.userUpdateTextEditingValue(
      TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: sel.start - 1),
        composing: TextRange.empty,
      ),
      SelectionChangedCause.keyboard,
    );
  }

  void _done() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _visible = false;
      _shift = false;
      _symbols = false;
      _anchor = null;
    });
  }

  String _label(String base) {
    if (_symbols) return base;
    return _shift ? base.toUpperCase() : base.toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(child: widget.child),
        if (_visible)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Focus(
              key: _keyboardKey,
              canRequestFocus: false,
              skipTraversal: true,
              descendantsAreFocusable: false,
              descendantsAreTraversable: false,
              child: ExcludeFocus(
                child: _KeyboardPanel(
                  symbols: _symbols,
                  shift: _shift,
                  onKey: (k) {
                    if (k == KeyAction.backspace) {
                      _backspace();
                    } else if (k == KeyAction.shift) {
                      setState(() => _shift = !_shift);
                    } else if (k == KeyAction.symbols) {
                      setState(() {
                        _symbols = !_symbols;
                        _shift = false;
                      });
                    } else if (k == KeyAction.done) {
                      _done();
                    } else if (k == KeyAction.space) {
                      _insert(' ');
                    } else {
                      _insert(_symbols ? k : _label(k));
                    }
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class KeyAction {
  static const backspace = '__bs__';
  static const shift = '__shift__';
  static const symbols = '__sym__';
  static const done = '__done__';
  static const space = '__space__';
}

class _KeyboardPanel extends StatelessWidget {
  const _KeyboardPanel({
    required this.symbols,
    required this.shift,
    required this.onKey,
  });

  final bool symbols;
  final bool shift;
  final ValueChanged<String> onKey;

  static const _letters = [
    ['a', 'z', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'],
    ['q', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l', 'm'],
    ['shift', 'w', 'x', 'c', 'v', 'b', 'n', 'é', 'è', 'bs'],
  ];

  static const _symbolRows = [
    ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
    ['@', '#', '-', '_', '/', ':', ';', '(', ')', '"'],
    ['abc', '.', ',', '?', '!', "'", '+', '=', '€', 'bs'],
  ];

  @override
  Widget build(BuildContext context) {
    final rows = symbols ? _symbolRows : _letters;
    return Material(
      color: const Color(0xF012100E),
      elevation: 18,
      child: SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: SalonTheme.line)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF1A1714), Color(0xFF0A0908)],
            ),
          ),
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final row in rows) ...[
                Row(
                  children: [
                    for (final key in row)
                      Expanded(
                        flex: key == 'shift' ||
                                key == 'bs' ||
                                key == 'abc' ||
                                key == 'sym'
                            ? 14
                            : 10,
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: _KeyCap(
                            label: _display(key),
                            accent: key == 'done' ||
                                (key == 'shift' && shift) ||
                                key == 'abc',
                            wide: key == 'shift' || key == 'bs' || key == 'abc',
                            onTap: () => onKey(_action(key)),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              Row(
                children: [
                  Expanded(
                    flex: 14,
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: _KeyCap(
                        label: symbols ? 'ABC' : '?123',
                        accent: symbols,
                        onTap: () => onKey(KeyAction.symbols),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 52,
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: _KeyCap(
                        label: 'espace',
                        onTap: () => onKey(KeyAction.space),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 18,
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: _KeyCap(
                        label: 'OK',
                        accent: true,
                        onTap: () => onKey(KeyAction.done),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _display(String key) {
    switch (key) {
      case 'shift':
        return '⇧';
      case 'bs':
        return '⌫';
      case 'abc':
        return 'ABC';
      default:
        if (symbols) return key;
        return shift ? key.toUpperCase() : key;
    }
  }

  String _action(String key) {
    switch (key) {
      case 'shift':
        return KeyAction.shift;
      case 'bs':
        return KeyAction.backspace;
      case 'abc':
        return KeyAction.symbols;
      default:
        return key;
    }
  }
}

class _KeyCap extends StatelessWidget {
  const _KeyCap({
    required this.label,
    required this.onTap,
    this.accent = false,
    this.wide = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool accent;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: accent
              ? SalonTheme.sand.withValues(alpha: 0.22)
              : SalonTheme.bgElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: accent
                ? SalonTheme.sand.withValues(alpha: 0.45)
                : SalonTheme.line,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: accent ? SalonTheme.sand : SalonTheme.text,
            fontSize: wide || label.length > 2 ? 15 : 18,
            fontWeight: FontWeight.w600,
            fontFamily: SalonTheme.uiFont,
          ),
        ),
      ),
    );
  }
}
