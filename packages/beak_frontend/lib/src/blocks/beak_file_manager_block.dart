part of 'beak_block.dart';

/// A data-bound file manager: a model's folder and file records rendered on
/// `OiFileManager`, via typed field bindings.
///
/// [nameField] names each entry. [isFolderField] separates folders from
/// files where a table stores both; leave it unbound for a table that stores
/// only files, and every entry lists as a file. [sizeField], [modifiedField],
/// and [thumbnailField] enrich the file rows when bound. Opening an entry
/// calls [onOpen] with its [BeakRecord].
///
/// ```dart
/// BeakFileManagerBlock(
///   model: const AssetModel(),
///   nameField: AssetModel.name,
///   isFolderField: AssetModel.isFolder,
///   sizeField: AssetModel.sizeInBytes,
///   modifiedField: AssetModel.updatedAt,
///   onOpen: (record) => openedAsset.value = AssetModel.id.readFrom(record),
/// );
/// ```
final class BeakFileManagerBlock extends BeakBlock {
  /// Creates a file-manager block over [model].
  const BeakFileManagerBlock({
    required this.model,
    required this.nameField,
    this.isFolderField,
    this.sizeField,
    this.modifiedField,
    this.thumbnailField,
    this.label = 'Files',
    this.onOpen,
    this.filter,
    super.span,
  });

  /// The model whose records become file/folder entries.
  final BeakModel model;

  /// Field supplying each entry's name.
  final BeakScalarField<Object> nameField;

  /// Boolean field marking folder entries, when the table has both.
  final BeakScalarField<bool>? isFolderField;

  /// Integer field supplying each file's size in bytes, when bound.
  final BeakScalarField<num>? sizeField;

  /// Field supplying each entry's last-modified instant, when bound.
  final BeakScalarField<DateTime>? modifiedField;

  /// Field supplying each file's thumbnail URL, when bound.
  final BeakScalarField<String>? thumbnailField;

  /// Accessibility label for the manager.
  final String label;

  /// Narrows the rows the block lists. A block reads one page of at most
  /// [BeakPagination.maxPerPage] rows, and says so beneath itself when the
  /// query matches more.
  final BeakFilter? filter;

  /// Invoked with the opened entry's record.
  final void Function(BeakRecord record)? onOpen;
}
