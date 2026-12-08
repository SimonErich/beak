part of '../beak_block_host.dart';

/// Fetches a [BeakProfileBlock]'s record and renders its identity on
/// `OiProfilePage`.
class _BeakProfileBlockView extends HookWidget {
  const _BeakProfileBlockView({required this.block});

  final BeakProfileBlock block;

  @override
  Widget build(BuildContext context) {
    final dataSource = beakDependencies(context)<BeakDataSource>();
    final repository = BeakResourceRepository(dataSource);
    // Keyed on the record's identity, not the block: a screen that builds its
    // block tree in `build` hands over a new block on every rebuild.
    final read = useBeakRead<BeakRecord?>(
      () => repository.getOne(block.model.table, block.recordId),
      initial: null,
      keys: [dataSource, block.model.table, block.recordId],
      source: dataSource,
      table: block.model.table,
    );

    final BeakRecord? profile = read.data;
    if (profile == null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: read.failure == null
            ? OiLabel.body(BeakLocalizations.of(context).loading)
            : _withReadFailure(context, read, const SizedBox.shrink()),
      );
    }

    return OiProfilePage(
      label: block.label,
      profile: OiProfileData(
        name: _readString(profile, block.nameField.column) ?? '',
        email: _readString(profile, block.emailField?.column) ?? '',
        avatarUrl: _readString(profile, block.avatarField?.column),
        role: _readString(profile, block.roleField?.column),
        bio: _readString(profile, block.bioField?.column),
      ),
      // Persist identity-field edits back onto the bound columns; fields
      // without a bound column (e.g. phone) report failure rather than
      // pretending to save.
      onFieldSave: (field, value) async {
        final BeakColumn? column = switch (field) {
          'name' => block.nameField.column,
          'email' => block.emailField?.column,
          'bio' => block.bioField?.column,
          _ => null,
        };
        if (column == null) {
          return false;
        }
        final result = await repository.update(
          block.model.table,
          block.recordId,
          BeakRecord(values: {column.key: BeakStringValue(value)}),
        );
        if (result case BeakOk(:final value)) {
          read.replace(value);
          return true;
        }
        return false;
      },
    );
  }
}
