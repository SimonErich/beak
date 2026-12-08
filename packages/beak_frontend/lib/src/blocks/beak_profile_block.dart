part of 'beak_block.dart';

/// A data-bound profile page: one record's identity fields rendered on
/// `OiProfilePage`.
///
/// [nameField] is the headline; [roleField] is the subtitle; [avatarField]
/// (a URL) is the avatar; [emailField] and [bioField] fill the identity
/// card. `OiProfilePage` has no cover/banner slot, so none is exposed.
///
/// ```dart
/// BeakProfileBlock(
///   model: const UserModel(),
///   recordId: 'u-1',
///   nameField: UserModel.name,
///   roleField: UserModel.role,
///   avatarField: UserModel.avatarUrl,
///   emailField: UserModel.email,
///   bioField: UserModel.bio,
/// );
/// ```
final class BeakProfileBlock extends BeakBlock {
  /// Creates a profile block for [recordId] of [model].
  const BeakProfileBlock({
    required this.model,
    required this.recordId,
    required this.nameField,
    this.emailField,
    this.roleField,
    this.avatarField,
    this.bioField,
    this.label = 'Profile',
    super.span,
  });

  /// The model the profile record belongs to.
  final BeakModel model;

  /// Primary key of the profile record.
  final Object recordId;

  /// Field supplying the display name.
  final BeakScalarField<Object> nameField;

  /// Field supplying the email, when bound.
  final BeakScalarField<Object>? emailField;

  /// Field supplying the role/subtitle, when bound.
  final BeakScalarField<Object>? roleField;

  /// Field supplying the avatar URL, when bound.
  final BeakScalarField<String>? avatarField;

  /// Field supplying the bio, when bound.
  final BeakScalarField<Object>? bioField;

  /// Accessibility label for the page.
  final String label;
}
