part of '../beak_configured_form.dart';

class _FormErrorRegistry {
  final anchors = <_FormErrorAnchorHandle>[];
  Future<void> revealFirst() async {
    for (final anchor in List.of(anchors)) {
      if (!anchor.canReveal) {
        continue;
      }
      await Scrollable.ensureVisible(
        anchor.context,
        alignment: .15,
        duration: const Duration(milliseconds: 180),
      );
      if (!anchor.canReveal) continue;
      FocusNode? focus;
      void visit(Element element) {
        if (focus != null) return;
        if (element.widget case EditableText(:final focusNode)) {
          if (focusNode.canRequestFocus) focus = focusNode;
        } else if (element.widget case Focus(focusNode: final node?)) {
          if (node.canRequestFocus) focus = node;
        }
        if (focus == null) element.visitChildElements(visit);
      }

      if (anchor.context case final Element element) {
        element.visitChildElements(visit);
      }
      if (focus != null) {
        focus!.requestFocus();
        return;
      }
    }
  }
}

/// Registers [child] as a field's error anchor when the form tracks anchors.
class _ErrorAnchor extends StatelessWidget {
  const _ErrorAnchor({
    required this.draft,
    required this.field,
    required this.enabled,
    required this.child,
  });

  final BeakDraftRecord draft;
  final BeakFieldRef<Object> field;
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final registry = context
        .dependOnInheritedWidgetOfExactType<_FormCommandScope>()
        ?.errorAnchors;
    return registry == null
        ? child
        : _FormErrorAnchor(
            registry: registry,
            draft: draft,
            field: field,
            enabled: enabled,
            child: child,
          );
  }
}

/// Registers its child as the place a field's error is shown, so the form can
/// scroll to and focus the first invalid field after a failed submit.
class _FormErrorAnchor extends HookWidget {
  const _FormErrorAnchor({
    required this.registry,
    required this.draft,
    required this.field,
    required this.enabled,
    required this.child,
  });
  final _FormErrorRegistry registry;
  final BeakDraftRecord draft;
  final BeakFieldRef<Object> field;
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final handle = useMemoized(_FormErrorAnchorHandle.new);
    handle.update(
      context: context,
      draft: draft,
      field: field,
      enabled: enabled,
    );
    useEffect(() {
      registry.anchors.add(handle);
      return () => registry.anchors.remove(handle);
    }, [registry]);
    return child;
  }
}

/// What the registry knows about one mounted anchor: the latest properties of
/// its widget and the element that hosts it.
final class _FormErrorAnchorHandle {
  late BuildContext context;
  late BeakDraftRecord _draft;
  late BeakFieldRef<Object> _field;
  late bool _enabled;

  void update({
    required BuildContext context,
    required BeakDraftRecord draft,
    required BeakFieldRef<Object> field,
    required bool enabled,
  }) {
    this.context = context;
    _draft = draft;
    _field = field;
    _enabled = enabled;
  }

  bool get canReveal {
    if (!context.mounted || !_enabled || !hasError) return false;
    var visible = true;
    context.visitAncestorElements((element) {
      if (element.widget
          case Offstage(offstage: true) ||
              ExcludeFocus(excluding: true) ||
              Visibility(visible: false)) {
        visible = false;
        return false;
      }
      return true;
    });
    return visible;
  }

  bool get hasError =>
      _draft.errors[_field.key]?.isNotEmpty == true ||
      _draft.controller.inputErrors.containsKey(_field.key);
}

int _errorsIn(BeakFormNode node, BeakDraftRecord owner) {
  if (node.visibleIf?.call(BeakFormReader(owner)) == false) return 0;
  return switch (node) {
    BeakFormLayout(:final children) => children.fold(
      0,
      (count, child) => count + _errorsIn(child, owner),
    ),
    BeakInput<Object>(:final field) => owner.errors[field.key]?.length ?? 0,
    BeakRelationInput(:final field) => owner.errors[field.key]?.length ?? 0,
    final BeakRelationTable table =>
      (owner.errors[table.field.key]?.length ?? 0) +
          owner
              .rows(table.field)
              .fold(0, (count, row) => count + _errorsIn(table.rowLayout, row)),
    _ => 0,
  };
}
