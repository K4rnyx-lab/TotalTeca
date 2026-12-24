import 'package:flutter/material.dart' as m;
import 'package:flutter/material.dart'
    show
        BuildContext,
        DropdownMenuItem,
        EdgeInsets,
        EdgeInsetsGeometry,
        InheritedWidget,
        InputDecoration,
        StatelessWidget,
        ValueChanged,
        VisualDensity,
        Widget;

/// Grupo de botones de opción, como RadioGroup de Flutter 3.35+: los Radio y RadioListTile de dentro toman de él
/// el valor elegido y a quién avisar.
class RadioGroup<T> extends StatelessWidget {
  const RadioGroup({super.key, required this.groupValue, required this.onChanged, required this.child});

  final T? groupValue;
  final ValueChanged<T?> onChanged;
  final Widget child;

  /// Como RadioGroup.maybeOf de Flutter 3.35+: el grupo que rodea a [context], para avisarle con onChanged.
  static GrupoRadio<T>? maybeOf<T>(BuildContext context) => GrupoRadio.de<T>(context);

  @override
  Widget build(BuildContext context) => GrupoRadio<T>(groupValue: groupValue, onChanged: onChanged, child: child);
}

/// Lo que ven los Radio de dentro de un [RadioGroup].
class GrupoRadio<T> extends InheritedWidget {
  const GrupoRadio({required this.groupValue, required this.onChanged, required super.child});

  final T? groupValue;
  final ValueChanged<T?> onChanged;

  static GrupoRadio<T>? de<T>(BuildContext context) => context.dependOnInheritedWidgetOfExactType<GrupoRadio<T>>();

  @override
  bool updateShouldNotify(GrupoRadio<T> old) => groupValue != old.groupValue || onChanged != old.onChanged;
}

class Radio<T> extends StatelessWidget {
  const Radio({super.key, required this.value, this.enabled, this.visualDensity});

  final T value;
  final bool? enabled;
  final VisualDensity? visualDensity;

  @override
  Widget build(BuildContext context) {
    final g = GrupoRadio.de<T>(context);
    return m.Radio<T>(
      value: value,
      groupValue: g?.groupValue,
      onChanged: enabled == false ? null : g?.onChanged,
      visualDensity: visualDensity,
    );
  }
}

class RadioListTile<T> extends StatelessWidget {
  const RadioListTile({
    super.key,
    required this.value,
    this.enabled,
    this.title,
    this.subtitle,
    this.secondary,
    this.dense,
    this.contentPadding,
  });

  final T value;
  final bool? enabled;
  final Widget? title;
  final Widget? subtitle;
  final Widget? secondary;
  final bool? dense;
  final EdgeInsetsGeometry? contentPadding;

  @override
  Widget build(BuildContext context) {
    final g = GrupoRadio.de<T>(context);
    return m.RadioListTile<T>(
      value: value,
      groupValue: g?.groupValue,
      onChanged: enabled == false ? null : g?.onChanged,
      title: title,
      subtitle: subtitle,
      secondary: secondary,
      dense: dense,
      contentPadding: contentPadding,
    );
  }
}

/// Como el de Flutter 3.35+, que llama initialValue a lo que antes era value.
class DropdownButtonFormField<T> extends StatelessWidget {
  const DropdownButtonFormField({
    super.key,
    required this.items,
    required this.onChanged,
    this.initialValue,
    this.hint,
    this.decoration,
    this.isExpanded = false,
    this.selectedItemBuilder,
  });

  final List<DropdownMenuItem<T>>? items;
  final m.DropdownButtonBuilder? selectedItemBuilder;
  final ValueChanged<T?>? onChanged;
  final T? initialValue;
  final Widget? hint;
  final InputDecoration? decoration;
  final bool isExpanded;

  @override
  Widget build(BuildContext context) => m.DropdownButtonFormField<T>(
    items: items,
    onChanged: onChanged,
    value: initialValue,
    hint: hint,
    decoration: decoration,
    isExpanded: isExpanded,
    selectedItemBuilder: selectedItemBuilder,
  );
}

/// SnackBar con persist (Flutter 3.35+). En 3.32 los avisos con botón ya se van solos al acabar su tiempo, que es lo
/// que pide `persist: false`.
class SnackBar extends m.SnackBar {
  const SnackBar({
    super.key,
    required super.content,
    super.backgroundColor,
    super.elevation,
    super.margin,
    super.padding,
    super.width,
    super.shape,
    super.hitTestBehavior,
    super.behavior,
    super.action,
    super.actionOverflowThreshold,
    super.showCloseIcon,
    super.closeIconColor,
    super.duration,
    super.animation,
    super.onVisible,
    super.dismissDirection,
    super.clipBehavior,
    this.persist,
  });

  final bool? persist;
}

/// Con onReorderItem (Flutter 3.35+), que recibe la posición final ya corregida.
class ReorderableListView extends StatelessWidget {
  const ReorderableListView({
    super.key,
    required this.children,
    required this.onReorderItem,
    this.shrinkWrap = false,
    this.buildDefaultDragHandles = true,
    this.padding,
  });

  final List<Widget> children;
  final void Function(int de, int a) onReorderItem;
  final bool shrinkWrap;
  final bool buildDefaultDragHandles;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => m.ReorderableListView(
    shrinkWrap: shrinkWrap,
    buildDefaultDragHandles: buildDefaultDragHandles,
    padding: padding,
    onReorder: (de, a) => onReorderItem(de, a > de ? a - 1 : a),
    children: children,
  );
}
