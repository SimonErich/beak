import 'package:beak_core/beak_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Translations for Beak-owned controls, independent of application resources.
///
/// Resource labels remain caller-owned. The default delegate supports English
/// and German; a caller can install a delegate returning a subclass for another
/// language. Without a delegate, [of] follows the ambient locale safely.
class BeakLocalizations {
  /// Creates the built-in translations for [locale].
  const BeakLocalizations(this.locale);

  /// Locale selected by the host application.
  final Locale locale;

  bool get _de => locale.languageCode == 'de';

  /// Status line while the form asks the server to check its values.
  String get formChecking => _de ? 'Werte werden geprüft…' : 'Checking values…';

  /// The empty choice of a three-state yes/no field.
  String get formNotSet => _de ? 'Nicht festgelegt' : 'Not set';

  /// Accessible name of the suggested dates beside the named date field.
  String formDateShortcuts(String label) =>
      _de ? 'Schnellauswahl für $label' : '$label shortcuts';

  /// Accessible name of the calendar picker beside date suggestions.
  String get formPickDate => _de ? 'Datum auswählen' : 'Pick a date';

  /// Unit hint of a file size entered as a number of bytes.
  String get formBytes => _de ? 'Byte' : 'Bytes';

  /// Label of one entry of a list of plain values.
  String get formListValue => _de ? 'Wert' : 'Value';

  /// Label of the start of a range.
  String get formRangeFrom => _de ? 'Von' : 'From';

  /// Label of the end of a range.
  String get formRangeTo => _de ? 'Bis' : 'To';

  /// A numeric editor holds text that is not a number.
  String get formEnterValidNumber =>
      _de ? 'Geben Sie eine gültige Zahl ein.' : 'Enter a valid number.';

  /// A money editor holds text that is not an amount.
  String get formEnterValidAmount =>
      _de ? 'Geben Sie einen gültigen Betrag ein.' : 'Enter a valid amount.';

  /// An exact amount uses a separator other than the displayed one.
  String get formEnterAmountWithSeparator => _de
      ? 'Geben Sie einen gültigen Betrag mit dem angezeigten Dezimaltrennzeichen ein.'
      : 'Enter a valid amount using the displayed decimal separator.';

  /// A percentage editor holds text that is not a number.
  String get formEnterValidPercentage => _de
      ? 'Geben Sie einen gültigen Prozentwert ein.'
      : 'Enter a valid percentage.';

  /// A JSON editor holds text that does not parse.
  String get formInvalidJson =>
      _de ? 'Muss gültiges JSON sein.' : 'Must be valid JSON.';

  /// An editor holds text the field's type cannot read.
  String get formValueTypeMismatch => _de
      ? 'Geben Sie einen Wert ein, der zum Feldtyp passt.'
      : 'Enter a value matching the declared field type.';

  /// A duration editor holds text that is not hours:minutes:seconds.
  String get formDurationFormat => _de
      ? 'Verwenden Sie Stunden:Minuten:Sekunden, zum Beispiel 2:30:00.'
      : 'Use hours:minutes:seconds, for example 2:30:00.';

  /// Shown while a stored image's address is resolved.
  String get formLoadingImage => _de ? 'Bild wird geladen…' : 'Loading image…';

  /// A picked file is larger than its column allows.
  String formFileTooLarge(int maxSizeInBytes) => _de
      ? 'Die Datei überschreitet die Grenze von $maxSizeInBytes Byte.'
      : 'The file exceeds the limit of $maxSizeInBytes bytes.';

  /// A staged file could not be uploaded while saving.
  String get formUploadFailed => _de
      ? 'Die Datei konnte nicht hochgeladen werden. Bitte versuchen Sie es erneut.'
      : 'Unable to upload the file. Please try again.';

  /// An abandoned staged file could not be deleted.
  String get formDiscardUploadFailed => _de
      ? 'Der ausstehende Upload konnte nicht verworfen werden.'
      : 'Unable to discard the pending upload.';

  /// Default heading of a CSV import.
  String get importTitle => _de ? 'Einträge importieren' : 'Import records';

  /// An import writes fields the account may not write.
  String get importFieldsNotWritable => _de
      ? 'Einige Importfelder darf Ihr Konto nicht schreiben.'
      : 'Some import fields are not writable by your account.';

  /// A bulk edit writes records or fields the account may not write.
  String get bulkEditNotWritable => _de
      ? 'Einige ausgewählte Einträge oder Felder darf Ihr Konto nicht schreiben.'
      : 'Some selected records or fields are not writable by your account.';

  /// A corrected import moved or changed a row that is already saved.
  String importRowAlreadySaved(int row) => _de
      ? 'Zeile $row wurde bereits gespeichert. Lassen Sie gespeicherte Zeilen unverändert an ihrer ursprünglichen Position.'
      : 'Row $row has already been saved. Keep saved rows unchanged and in their original positions.';

  /// A record of a bulk edit was deleted before it was reloaded.
  String recordNoLongerAvailable(String id) => _de
      ? 'Der Eintrag $id ist nicht mehr verfügbar.'
      : 'Record $id is no longer available.';

  /// The source or fields of a batch changed before it was submitted.
  String get importSourceChanged => _de
      ? 'Die Quelle des Stapels hat sich vor dem Absenden geändert. Beginnen Sie eine neue Prüfung.'
      : 'The batch source changed before submission. Start a new review.';

  /// A batch row's save has no confirmed outcome.
  String get importNotConfirmed => _de
      ? 'Der aktuelle Eintrag wurde nicht als gespeichert bestätigt.'
      : 'The current record has not been confirmed saved.';

  /// Reloads a record after another editor saved first, to merge the edits.
  String get formCompareLatest =>
      _de ? 'Mit aktueller Version vergleichen' : 'Compare with latest version';

  /// Heading of the notice offering a stored draft.
  String get formDraftAvailable => _de
      ? 'Ein nicht abgeschlossener Entwurf ist verfügbar'
      : 'An unfinished draft is available';

  /// Loads the stored draft into the form.
  String get formResumeDraft => _de ? 'Entwurf fortsetzen' : 'Resume draft';

  /// Deletes the stored draft.
  String get formDiscardStoredDraft =>
      _de ? 'Gespeicherten Entwurf verwerfen' : 'Discard saved draft';

  /// The user's own value in a merge conflict.
  String formYourValue(String value) =>
      _de ? 'Ihr Entwurf: $value' : 'Your draft: $value';

  /// The value another editor saved, in a merge conflict.
  String formLatestValue(String value) =>
      _de ? 'Aktuelle Version: $value' : 'Latest version: $value';

  /// Keeps the user's own value in a merge conflict.
  String get formKeepDraft => _de ? 'Entwurf behalten' : 'Keep draft';

  /// Takes the other editor's value in a merge conflict.
  String get formUseLatest =>
      _de ? 'Aktuelle Version übernehmen' : 'Use latest';

  /// Banner after a save whose outcome is not known.
  String get formSaveUnknown => _de
      ? 'Der Status einiger Speichervorgänge ist unbekannt. Prüfen Sie den Speicherstatus, bevor Sie fortfahren.'
      : 'Some save results are unknown. Check the save status before continuing.';

  /// Banner after a save that applied only part of the graph.
  String formPartlySaved(int count) => _de
      ? (count == 1
            ? '1 Änderung gespeichert. Die übrigen Änderungen benötigen noch Ihre Aufmerksamkeit.'
            : '$count Änderungen gespeichert. Die übrigen Änderungen benötigen noch Ihre Aufmerksamkeit.')
      : (count == 1
            ? '1 change saved. The remaining changes still need attention.'
            : '$count changes saved. The remaining changes still need attention.');

  /// Asks the server for the receipt of a save whose outcome is not known.
  String get formCheckSaveStatus =>
      _de ? 'Speicherstatus prüfen' : 'Check save status';

  /// Position in a multi-step form.
  String formStepOf(int current, int total) =>
      _de ? 'Schritt $current von $total' : 'Step $current of $total';

  /// Moves a multi-step form back one step.
  String get formPrevious => _de ? 'Vorheriger Schritt' : 'Previous';

  /// Moves a multi-step form forward one step.
  String get formNext => _de ? 'Weiter' : 'Next';

  /// Moves a multi-step form forward, or confirms the review.
  String get formContinue => _de ? 'Weiter' : 'Continue';

  /// Saves the last step of a multi-step form.
  String get formFinish => _de ? 'Abschließen' : 'Finish';

  /// Saves what a partial save left over.
  String get formSaveRemaining =>
      _de ? 'Übrige Änderungen speichern' : 'Save remaining changes';

  /// Opens the review of a form's changes.
  String get formReviewChanges => _de ? 'Änderungen prüfen' : 'Review changes';

  /// Resets a form to the saved record.
  String get formDiscardChanges =>
      _de ? 'Änderungen verwerfen' : 'Discard changes';

  /// Body of the review when the form has nothing to save.
  String get formNoChanges => _de
      ? 'Keine Feld- oder Beziehungsänderungen.'
      : 'No field or relationship changes.';

  /// Count in the change bar.
  String formUnsavedChanges(int count) => _de
      ? '$count ${count == 1 ? 'ungespeicherte Änderung' : 'ungespeicherte Änderungen'}'
      : '$count unsaved ${count == 1 ? 'change' : 'changes'}';

  /// Count of invalid fields in the change bar.
  String formFieldsNeedAttention(int count) => _de
      ? (count == 1
            ? '1 Feld benötigt Aufmerksamkeit'
            : '$count Felder benötigen Aufmerksamkeit')
      : '$count ${count == 1 ? 'field needs' : 'fields need'} attention';

  /// Title of the dialog shown while a save is running.
  String get formSaveInProgress => _de ? 'Speichern läuft' : 'Save in progress';

  /// Body of the dialog shown while a save is running.
  String get formWaitForSave => _de
      ? 'Warten Sie auf das Speicherergebnis, bevor Sie dieses Formular verlassen.'
      : 'Wait for the save result before leaving this form.';

  /// Accessible name of the leave confirmation.
  String get formUnsavedChangesLabel =>
      _de ? 'Ungespeicherte Änderungen' : 'Unsaved changes';

  /// Title of the leave confirmation.
  String get formLeaveQuestion =>
      _de ? 'Dieses Formular verlassen?' : 'Leave this form?';

  /// Leave confirmation when a save outcome is unknown.
  String get formLeaveUnknown => _de
      ? 'Der Status einiger Speichervorgänge ist unbekannt. Beim Verlassen werden bereits gespeicherte Änderungen nicht rückgängig gemacht. Bleiben Sie, um den Speicherstatus zu prüfen.'
      : 'Some save results are unknown. Leaving cannot undo changes already saved. Stay to check the save status.';

  /// Leave confirmation after a partial save.
  String get formLeavePartial => _de
      ? 'Einige Änderungen sind bereits gespeichert. Nur die übrigen ungespeicherten Änderungen verwerfen?'
      : 'Some changes are already saved. Discard only the remaining unsaved changes?';

  /// Leave confirmation when a local draft keeps the edits.
  String get formLeaveStored => _de
      ? 'Ihr Entwurf ist lokal gespeichert und kann fortgesetzt werden, wenn Sie zurückkehren.'
      : 'Your draft is stored locally and can be resumed when you return.';

  /// Leave confirmation when the edits would be lost.
  String get formLeaveDiscard => _de
      ? 'Die ungespeicherten Änderungen in diesem Formular verwerfen?'
      : 'Discard the unsaved changes in this form?';

  /// Stays on the form.
  String get formStay => _de ? 'Bleiben' : 'Stay';

  /// Leaves the form.
  String get formLeave => _de ? 'Verlassen' : 'Leave';

  /// File picker button of an upload field.
  String get formChooseFile => _de ? 'Datei auswählen' : 'Choose file';

  /// File picker button while a file is being read.
  String get formPreparingFile =>
      _de ? 'Datei wird vorbereitet…' : 'Preparing file…';

  /// Clears the file of an upload field.
  String get formRemoveFile => _de ? 'Datei entfernen' : 'Remove file';

  /// Shown when the platform picker fails.
  String get formOpenFileFailed => _de
      ? 'Die Datei konnte nicht geöffnet werden. Bitte versuchen Sie es erneut.'
      : 'Unable to open the file. Please try again.';

  /// Screen-reader name of an upload field's picker button.
  String formChooseFileFor(String label) =>
      _de ? 'Datei auswählen für $label' : 'Choose file for $label';

  /// Screen-reader name of an upload field's remove button.
  String formRemoveFileFrom(String label) =>
      _de ? 'Datei entfernen aus $label' : 'Remove file from $label';

  /// Explains what a gallery's first picture is for.
  String get formGalleryHint => _de
      ? 'Das erste Bild ist das Titelbild. Bilder und Reihenfolge werden mit dem Eintrag gespeichert.'
      : 'The first image is the cover. Images and ordering are saved with the record.';

  /// Shown by a gallery without pictures.
  String get formGalleryEmpty => _de ? 'Noch keine Bilder.' : 'No images yet.';

  /// Heading of a gallery's first picture.
  String get formCoverImage => _de ? 'Titelbild' : 'Cover image';

  /// Heading of a gallery picture; [number] counts from one.
  String formImageNumber(int number) => _de ? 'Bild $number' : 'Image $number';

  /// Moves a gallery picture one place towards the front.
  String get formMoveEarlier => _de ? 'Weiter nach vorn' : 'Move earlier';

  /// Moves a gallery picture one place towards the back.
  String get formMoveLater => _de ? 'Weiter nach hinten' : 'Move later';

  /// Removes a gallery picture.
  String get formRemoveImage => _de ? 'Bild entfernen' : 'Remove image';

  /// Adds a gallery picture.
  String get formAddImage => _de ? 'Bild hinzufügen' : 'Add image';

  /// Adds a new row to the named related collection.
  String formAddRow(String label) => _de ? '$label hinzufügen' : 'Add $label';

  /// Screen-reader name of the move-earlier button of picture [number].
  String formMoveImageEarlier(int number) =>
      _de ? 'Bild $number weiter nach vorn' : 'Move image $number earlier';

  /// Screen-reader name of the move-later button of picture [number].
  String formMoveImageLater(int number) =>
      _de ? 'Bild $number weiter nach hinten' : 'Move image $number later';

  /// Screen-reader name of the remove button of picture [number].
  String formRemoveImageNumber(int number) =>
      _de ? 'Bild $number entfernen' : 'Remove image $number';

  /// Removes a row of a related-records table.
  String get formRemove => _de ? 'Entfernen' : 'Remove';

  /// Opens the advanced fields of a related-records row.
  String get formAdvanced => _de ? 'Erweitert' : 'Advanced';

  /// Screen-reader name of the remove button of row [number] of [label].
  String formRemoveRow(String label, int number) =>
      _de ? '$label $number entfernen' : 'Remove $label $number';

  /// Screen-reader name of the advanced button of row [number] of [label].
  String formAdvancedRow(String label, int number) => _de
      ? 'Erweiterte Angaben zu $label $number'
      : 'Advanced options for $label $number';

  /// Shown instead of a form whose record could not be loaded.
  String get formLoadFailed => _de
      ? 'Das Formular konnte nicht geladen werden.'
      : 'The form could not be loaded.';

  /// Heading of a wizard step: its position and its [title].
  String formStepHeading(int current, int total, String title) => _de
      ? 'Schritt $current von $total: $title'
      : 'Step $current of $total: $title';

  /// Edits the named section, item or record.
  String formEditNamed(String name) => _de ? '$name bearbeiten' : 'Edit $name';

  /// Removes the named item.
  String formRemoveNamed(String name) =>
      _de ? '$name entfernen' : 'Remove $name';

  /// Screen-reader description of a field changed since the last save.
  String get formModified => _de ? 'Geändert' : 'Modified';

  /// Screen-reader description of a row added since the last save.
  String get formAddedUnsaved =>
      _de ? 'Hinzugefügt, noch nicht gespeichert' : 'Added item, not saved';

  /// Explains which [labels] must be chosen before this picker has options.
  String formSelectFirst(String labels) =>
      _de ? 'Wählen Sie zuerst $labels aus.' : 'Select $labels first.';

  /// Loads a picker's options again after a failure.
  String get formRetryOptions =>
      _de ? 'Optionen erneut laden' : 'Retry options';

  /// Accessible name of a picker's loading indicator.
  String get formLoadingOptions =>
      _de ? 'Optionen werden geladen' : 'Loading options';

  /// Shown by a picker whose search found nothing.
  String get formNoMatchingOptions =>
      _de ? 'Keine passenden Optionen.' : 'No matching options.';

  /// A code lookup found no record.
  String get formCodeNoMatch => _de
      ? 'Kein verfügbarer Eintrag passt zu diesem Code.'
      : 'No available record matches this code.';

  /// A code lookup found several records.
  String get formCodeAmbiguous => _de
      ? 'Dieser Code passt zu mehr als einem Eintrag.'
      : 'This code matches more than one record.';

  /// Creates a new related record of the named kind.
  String formCreateRecord(String label) =>
      _de ? '$label anlegen' : 'Create $label';

  /// Creates a new related record when the picker names no kind.
  String get formCreateNew => _de ? 'Neu anlegen' : 'Create new';

  /// Accessible name of a catalog's category switch.
  String get formCatalogCategories =>
      _de ? 'Katalogkategorien' : 'Catalog categories';

  /// Accessible name of a catalog's group pagination.
  String get formCatalogGroups => _de ? 'Gruppen' : 'Groups';

  /// A catalog matched more options than it may show.
  String get formCatalogTooMany => _de
      ? 'Zu viele Katalogoptionen. Verfeinern Sie die Suche oder die Filter.'
      : 'Too many catalog options. Refine the search or filters.';

  /// A catalog's pages changed while they loaded.
  String get formCatalogChanged => _de
      ? 'Der Katalog hat sich beim Laden geändert. Wiederholen Sie die Suche.'
      : 'The catalog changed while loading. Retry the search.';

  /// Label of a catalog option's variant picker.
  String get formVariant => _de ? 'Variante' : 'Variant';

  /// Accessible name of the variant picker of the named option.
  String formVariantFor(String name) =>
      _de ? 'Variante für $name' : 'Variant for $name';

  /// Lowers the quantity of the named option.
  String formDecrease(String name) =>
      _de ? '$name verringern' : 'Decrease $name';

  /// Raises the quantity of the named option.
  String formIncrease(String name) => _de ? '$name erhöhen' : 'Increase $name';

  /// Opens a row's further fields.
  String get formOptions => _de ? 'Optionen' : 'Options';

  /// Opens the further fields of the named row.
  String formOptionsFor(String name) =>
      _de ? 'Optionen für $name' : 'Options for $name';

  /// Opens the further fields of row [number], of the named option if given.
  String formOptionsForItem(int number, {String? name}) =>
      switch ((name, _de)) {
        (null, true) => 'Optionen für Position $number',
        (null, false) => 'Options for item $number',
        (final String name, true) => 'Optionen für $name, Position $number',
        (final String name, false) => 'Options for $name item $number',
      };

  /// Review label of a changed field.
  String get formChangeUpdated => _de ? 'Geändert' : 'Changed';

  /// Review label of a related record to be created.
  String get formChangeCreated => _de ? 'Neu' : 'Added';

  /// Review label of a relationship to be detached.
  String get formChangeDetached => _de ? 'Verknüpfung entfernt' : 'Unlinked';

  /// Review label of an owned record to be deleted.
  String get formChangeDeleted => _de ? 'Gelöscht' : 'Deleted';

  /// Change-bar summary of a related record to be created.
  String formChangeAddedNamed(String label) =>
      _de ? '$label hinzugefügt' : '$label added';

  /// Change-bar summary of an owned record to be deleted.
  String formChangeDeletedNamed(String label) =>
      _de ? '$label gelöscht' : '$label deleted';

  /// Change-bar summary of a relationship to be detached.
  String formChangeRemovedNamed(String label) =>
      _de ? '$label entfernt' : '$label removed';

  /// Inspector origin of a value derived from other fields.
  String get formOriginDerived =>
      _de ? 'Aus verfolgten Feldern abgeleitet' : 'Derived from tracked fields';

  /// Inspector origin of a value that still equals the saved record.
  String get formOriginPersisted =>
      _de ? 'Gespeicherter Stand' : 'Persisted baseline';

  /// Inspector origin of a value changed in the draft.
  String get formOriginDraft => _de ? 'Entwurfswert' : 'Draft value';

  /// Inspector note that the user replaced a supplied value.
  String get formOriginOverridden =>
      _de ? '(manuell überschrieben)' : '(manually overridden)';

  /// Title of the development form inspector.
  String get formInspector => _de ? 'Formularinspektor' : 'Form inspector';

  /// Inspector state of a shown field.
  String get formVisible => _de ? 'Sichtbar' : 'Visible';

  /// Inspector state of a hidden field.
  String get formHidden => _de ? 'Ausgeblendet' : 'Hidden';

  /// Inspector state of an editable field.
  String get formEditable => _de ? 'Bearbeitbar' : 'Editable';

  /// Inspector state of a field that cannot be edited.
  String get formReadOnly => _de ? 'Schreibgeschützt' : 'Read only';

  /// Inspector list of the fields a value is computed from.
  String formDependsOn(String fields) =>
      _de ? 'Hängt ab von: $fields' : 'Depends on: $fields';

  /// Opens the menu that holds a form's model commands.
  String get formMoreActions => _de ? 'Weitere Aktionen' : 'More actions';

  /// A yes-or-no attribute holds something else.
  String get formChooseYesOrNo =>
      _de ? 'Wählen Sie Ja oder Nein.' : 'Choose Yes or No.';

  /// A choice holds an option that is not offered or not available.
  String get formChooseAvailableOption => _de
      ? 'Wählen Sie eine verfügbare Option.'
      : 'Choose an available option.';

  /// Caption of the recommended option among relation cards.
  String get formDefaultOption => _de ? 'Standard' : 'Default';

  /// Label of a catalog's search field.
  String get formSearchCatalog =>
      _de ? 'Katalog durchsuchen' : 'Search catalog';

  /// Adds one option of a catalog to the selection.
  String get formCatalogAdd => _de ? 'Hinzufügen' : 'Add';

  /// A newly created related record still has invalid fields.
  String get formCompleteNewRelated => _de
      ? 'Vervollständigen Sie den neuen verknüpften Eintrag.'
      : 'Complete the new related record.';

  /// A staged related record no longer matches the picker's prerequisites.
  String get formSelectForPrerequisites => _de
      ? 'Legen Sie einen Eintrag für die aktuellen Voraussetzungen an oder wählen Sie einen aus.'
      : 'Create or select a record for the current prerequisites.';

  /// A picker points at a staged draft that was removed from the form.
  String get formRelatedDraftGone => _de
      ? 'Der verknüpfte Entwurf ist nicht mehr ausgewählt.'
      : 'The related draft is no longer selected.';

  /// A chosen option is no longer among the picker's options.
  String get formSelectionUnavailable => _de
      ? 'Die Auswahl ist nicht mehr verfügbar.'
      : 'Selection is no longer available.';

  /// A loaded selection does not match the picker's current options.
  String get formSelectedUnavailable => _de
      ? 'Der ausgewählte Eintrag ist für diese Werte nicht verfügbar.'
      : 'The selected record is not available for these values.';

  /// A related-records table holds fewer rows than it requires.
  String formMinRows(int count) => _de
      ? (count == 1
            ? 'Fügen Sie mindestens 1 Zeile hinzu.'
            : 'Fügen Sie mindestens $count Zeilen hinzu.')
      : 'Add at least $count ${count == 1 ? 'row' : 'rows'}.';

  /// A related-records table has a row with invalid fields.
  String get formCompleteRows => _de
      ? 'Vervollständigen Sie die verknüpften Zeilen.'
      : 'Complete the related rows.';

  /// A loaded value cannot be shown by the field's editor.
  String get formStoredValueUnreadable => _de
      ? 'Der gespeicherte Wert passt nicht zu diesem Feldtyp. Geben Sie einen gültigen Wert ein.'
      : 'The stored value does not match this field type. Enter a valid value.';

  /// The record being edited was deleted elsewhere.
  String get formRecordGone => _de
      ? 'Der Eintrag existiert nicht mehr.'
      : 'The record no longer exists.';

  /// A related record being edited was deleted elsewhere.
  String get formRelatedRecordGone => _de
      ? 'Der verknüpfte Eintrag existiert nicht mehr.'
      : 'The related record no longer exists.';

  /// A model command may not run on this record.
  String get formActionNotPermitted =>
      _de ? 'Diese Aktion ist nicht erlaubt.' : 'This action is not permitted.';

  /// A model command cannot run in the record's current state.
  String get formActionUnavailable => _de
      ? 'Diese Aktion ist im aktuellen Zustand nicht verfügbar.'
      : 'This action is unavailable in the current state.';

  /// A model command's outcome is unknown; running it again checks its receipt.
  String get formActionOutcomeUnknown => _de
      ? 'Das Ergebnis ist noch nicht bekannt. Führen Sie die Aktion erneut aus, um den vorhandenen Beleg zu prüfen; sie wird nicht doppelt gesendet.'
      : 'The outcome is not yet known. Run this action again to check its existing receipt; it will not be submitted twice.';

  /// A link action was given an address Beak does not open.
  String get linkUnsupported => _de
      ? 'Diese Linkadresse wird nicht unterstützt.'
      : 'This link address is not supported.';

  /// No application on the device handles a link.
  String get linkNoApplication => _de
      ? 'Keine Anwendung kann diesen Link öffnen.'
      : 'No application is available to open this link.';

  /// Opening a link failed.
  String get linkCouldNotOpen => _de
      ? 'Der Link konnte nicht geöffnet werden.'
      : 'The link could not be opened.';

  /// A link action's record has no address to open.
  String get linkNoAddress => _de
      ? 'Es ist keine Kontaktadresse verfügbar.'
      : 'No contact address is available.';

  /// Conflict label of a draft row whose record was deleted elsewhere.
  String formRemovedRemotely(String name) => _de
      ? '$name wurde an anderer Stelle entfernt. Als neuen Eintrag behalten oder verwerfen.'
      : '$name was removed remotely. Keep as a new record or discard it.';

  /// The draft's side of a conflict over a row deleted elsewhere.
  String get formRecreate => _de ? 'Neu anlegen' : 'Recreate';

  /// Local draft storage failed; the edits are still in the form.
  String get formDraftStoreFailed => _de
      ? 'Der Entwurf konnte nicht gespeichert werden. Ihre aktuellen Änderungen bleiben erhalten.'
      : 'The draft could not be stored. Your current edits remain available.';

  /// A resumed pending save belongs to an older version of the form.
  String get formDraftChangedSinceSubmission => _de
      ? 'Das Formular hat sich seit dem Absenden geändert. Die gespeicherte Transaktion wird vor dem Bearbeiten geprüft.'
      : 'The form changed since submission. Checking the saved transaction before editing.';

  /// A stored draft was too old or no longer fitted the form.
  String get formDraftDiscarded => _de
      ? 'Ein abgelaufener oder nicht kompatibler gespeicherter Entwurf wurde verworfen.'
      : 'An expired or incompatible saved draft was discarded.';

  /// A stored draft could not be decoded.
  String get formDraftUnreadable => _de
      ? 'Der gespeicherte Entwurf konnte nicht gelesen werden. Sie können weiter bearbeiten.'
      : 'The saved draft could not be read. You can continue editing.';

  /// The save receipt could not be written to local draft storage.
  String get formSaveStatusNotStored => _de
      ? 'Der Speicherstatus konnte nicht lokal gespeichert werden. Lassen Sie dieses Formular geöffnet, bis das Ergebnis feststeht.'
      : 'The save status could not be stored locally. Keep this form open until the result is known.';

  /// A stored draft does not fit the current form definition.
  String get formDraftIncompatible => _de
      ? 'Dieser gespeicherte Entwurf passt nicht zum aktuellen Formular.'
      : 'This saved draft is incompatible with the current form.';

  /// Removing a stored draft failed.
  String get formDraftRemoveFailed => _de
      ? 'Der gespeicherte Entwurf konnte nicht entfernt werden.'
      : 'The stored draft could not be removed.';

  /// A resumed draft cannot bring back file bytes or passwords.
  String get formDraftResumedWithoutFiles => _de
      ? 'Entwurf fortgesetzt. Wählen Sie noch nicht gespeicherte Dateien erneut aus; Dateiinhalte und Passwörter werden nicht gespeichert.'
      : 'Resumed draft. Select any uncommitted files again; file bytes and passwords are not stored.';

  /// The recovery snapshot written before a save could not be stored.
  String get formRecoverySnapshotFailed => _de
      ? 'Die Wiederherstellungskopie konnte nicht gespeichert werden. Es wurde nichts gesendet.'
      : 'The recovery snapshot could not be stored. Nothing was submitted.';

  /// Sign-in action and screen title.
  String get authSignIn => _de ? 'Anmelden' : 'Sign in';

  /// Sign-out shell action.
  String get authSignOut => _de ? 'Abmelden' : 'Sign out';

  /// Accessible name of the account menu, with the account's name when known.
  String accountMenu(String? name) => switch ((name, _de)) {
    (null, true) => 'Kontomenü',
    (null, false) => 'Account menu',
    (final String name, true) => 'Kontomenü, $name',
    (final String name, false) => 'Account menu, $name',
  };

  /// The account menu's name for a signed-in account without a name.
  String get signedInAccount => _de ? 'Angemeldet' : 'Signed in';

  /// Shows the panel in its light theme.
  String get themeLight => _de ? 'Helles Design' : 'Light theme';

  /// Shows the panel in its dark theme.
  String get themeDark => _de ? 'Dunkles Design' : 'Dark theme';

  /// Follows the device's light or dark setting.
  String get themeSystem => _de ? 'Wie System' : 'Match system';

  /// Registration action and screen title.
  String get authRegister => _de ? 'Konto erstellen' : 'Create account';

  /// Password recovery screen title.
  String get authRecover => _de ? 'Passwort zurücksetzen' : 'Reset password';

  /// Email field label.
  String get authEmail => _de ? 'E-Mail-Adresse' : 'Email address';

  /// Sign-in identifier label: an account name is not always an email address.
  String get authIdentifier =>
      _de ? 'Benutzername oder E-Mail-Adresse' : 'Username or email';

  /// Password field label.
  String get authPassword => _de ? 'Passwort' : 'Password';

  /// Password confirmation label.
  String get authConfirmPassword =>
      _de ? 'Passwort bestätigen' : 'Confirm password';

  /// Verification code label.
  String get authCode => _de ? 'Bestätigungscode' : 'Verification code';

  /// Initial email verification action.
  String get authSendCode => _de ? 'Code senden' : 'Send code';

  /// Verification action.
  String get authVerifyCode => _de ? 'Code bestätigen' : 'Verify code';

  /// Resend action.
  String get authResendCode => _de ? 'Code erneut senden' : 'Resend code';

  /// Reset completion action.
  String get authSavePassword => _de ? 'Passwort speichern' : 'Save password';

  /// Link to recovery.
  String get authForgotPassword =>
      _de ? 'Passwort vergessen?' : 'Forgot password?';

  /// Link back to login.
  String get authBackToLogin =>
      _de ? 'Zurück zur Anmeldung' : 'Back to sign in';

  /// Neutral verification notice that does not reveal account existence.
  String get authCodeSent => _de
      ? 'Prüfen Sie Ihr E-Mail-Postfach auf einen Bestätigungscode.'
      : 'Check your email for a verification code.';

  /// Confirmation mismatch.
  String get authPasswordsDiffer => _de
      ? 'Die Passwörter stimmen nicht überein.'
      : 'The passwords do not match.';

  /// Safe, localized auth errors never expose raw backend descriptions.
  String authError(BeakException error) => switch (error) {
    BeakAuthenticationException() =>
      _de
          ? 'Die Anmeldung ist fehlgeschlagen. Prüfen Sie Ihre Zugangsdaten.'
          : 'Sign-in failed. Check your credentials.',
    BeakAuthorizationException() =>
      _de
          ? 'Dieses Konto hat keinen Zugriff auf dieses Admin-Panel.'
          : 'This account cannot access this panel.',
    BeakValidationException(:final fieldErrors)
        when fieldErrors.containsKey('confirmation') =>
      authPasswordsDiffer,
    BeakValidationException(:final fieldErrors)
        when fieldErrors.containsKey('email') =>
      validationMessage(const BeakEmail()),
    BeakValidationException() =>
      _de
          ? 'Prüfen Sie Ihre Eingaben und versuchen Sie es erneut.'
          : 'Check your entries and try again.',
    BeakConflictException() =>
      _de
          ? 'Bitte warten Sie kurz und versuchen Sie es erneut.'
          : 'Please wait briefly and try again.',
    _ => operationFailed,
  };

  /// Built-in delegate for the host application's localization delegates.
  static const LocalizationsDelegate<BeakLocalizations> delegate =
      _BeakLocalizationsDelegate();

  /// Locales translated by the built-in delegate.
  static const supportedLocales = [Locale('en'), Locale('de')];

  /// Default translations for context-free configuration helpers.
  static const english = BeakLocalizations(Locale('en'));

  /// Reads installed translations or follows the context locale with fallback.
  static BeakLocalizations of(BuildContext context) =>
      Localizations.of<BeakLocalizations>(context, BeakLocalizations) ??
      BeakLocalizations(
        Localizations.maybeLocaleOf(context) ?? const Locale('en'),
      );

  /// Loading indicator label.
  String get loading => _de ? 'Wird geladen…' : 'Loading…';

  /// Create action label.
  String get create => _de ? 'Erstellen' : 'Create';

  /// Edit action label.
  String get edit => _de ? 'Bearbeiten' : 'Edit';

  /// Save action label.
  String get save => _de ? 'Speichern' : 'Save';

  /// Applies edits to the owning draft without saving the record.
  String get apply => _de ? 'Übernehmen' : 'Apply';

  /// Pending save label.
  String get saving => _de ? 'Wird gespeichert…' : 'Saving…';

  /// Delete action label.
  String get delete => _de ? 'Löschen' : 'Delete';

  /// Archive action label.
  String get archive => _de ? 'Archivieren' : 'Archive';

  /// An action became unavailable before it could execute.
  String get actionDenied => _de
      ? 'Sie haben keine Berechtigung für diese Aktion.'
      : 'You do not have permission to perform this action.';

  /// Detail action label.
  String get view => _de ? 'Ansehen' : 'View';

  /// Cancel action label.
  String get cancel => _de ? 'Abbrechen' : 'Cancel';

  /// Confirmation action label.
  String get confirm => _de ? 'Bestätigen' : 'Confirm';

  /// Close action label.
  String get close => _de ? 'Schließen' : 'Close';

  /// Clear a nullable input or active filter.
  String get clear => _de ? 'Leeren' : 'Clear';

  /// Chip summary of a date filter that only has an upper bound.
  String filterThrough(String end) => _de ? 'Bis $end' : 'Through $end';

  /// Chip summary of a date filter that only has a lower bound.
  String filterFrom(String start) => _de ? 'Ab $start' : 'From $start';

  /// Chip summary of an active filter with no more specific description.
  String get filterActive => _de ? 'Aktiv' : 'Active';

  /// Accessible name of the popover that edits the filter [label].
  String filterEditorLabel(String label) =>
      _de ? 'Filter $label' : '$label filter';

  /// Record detail section label.
  String get details => _de ? 'Details' : 'Details';

  /// The attention list when nothing needs anyone to act.
  String get attentionAllClear => _de
      ? 'Alles erledigt – nichts braucht gerade Aufmerksamkeit.'
      : 'All clear – nothing needs attention right now.';

  /// The attention rows beyond the ones shown.
  String attentionMore(int count) => _de
      ? (count == 1 ? '1 weiterer Punkt' : '$count weitere Punkte')
      : (count == 1 ? '1 more item' : '$count more items');

  /// Says a summary shows only its first groups.
  String get summaryTruncated => _de
      ? 'Nur die ersten Gruppen werden gezeigt. Filtern Sie enger, um alle zu sehen.'
      : 'Only the first groups are shown. Narrow the filters to see every group.';

  /// Expands the collapsed sidebar.
  String get expandSidebar =>
      _de ? 'Seitenleiste ausklappen' : 'Expand sidebar';

  /// Collapses the sidebar to its icons.
  String get collapseSidebar =>
      _de ? 'Seitenleiste einklappen' : 'Collapse sidebar';

  /// The accessible name of the panel's primary rail.
  String primaryNavigation(String panel) =>
      _de ? '$panel, Hauptnavigation' : '$panel primary navigation';

  /// The accessible name of a summary's chart or table switch.
  String summaryPresentation(String title) =>
      _de ? '$title, Darstellung' : '$title presentation';

  /// The row a ranking folds its remaining groups into.
  String summaryOthers(int count) =>
      _de ? 'Weitere ($count)' : 'Others ($count)';

  /// The heading of the attention panel opened from the top bar.
  String get attentionTitle =>
      _de ? 'Braucht Aufmerksamkeit' : 'Needs attention';

  /// The accessible name of the attention bell, with how many items wait.
  String attentionBell(int count) =>
      _de ? 'Hinweise, $count offen' : 'Notifications, $count open';

  /// The accessible name of the help button and its dialog's close action.
  String get help => _de ? 'Hilfe' : 'Help';

  /// The heading of the keyboard shortcuts in the help dialog.
  String get keyboardShortcuts => _de ? 'Tastenkürzel' : 'Keyboard shortcuts';

  /// The shortcut that opens the search.
  String get shortcutSearch => _de ? 'Suche öffnen' : 'Open search';

  /// The button gathering a page's further actions into one menu.
  String get moreActions => _de ? 'Weitere' : 'More';

  /// Toggle that reveals a page's aside on a narrow screen.
  String get summary => _de ? 'Übersicht' : 'Summary';

  /// Default first form tab.
  String get general => _de ? 'Allgemein' : 'General';

  /// Filter choice that disables the filter.
  String get all => _de ? 'Alle' : 'All';

  /// Detail-page metadata aside heading.
  String get metadata => _de ? 'Metadaten' : 'Metadata';

  /// Creation timestamp label.
  String get createdAt => _de ? 'Erstellt am' : 'Created at';

  /// Last-update timestamp label.
  String get updatedAt => _de ? 'Geändert am' : 'Updated at';

  /// Soft-delete timestamp label.
  String get deletedAt => _de ? 'Gelöscht am' : 'Deleted at';

  /// Additional record fields section.
  String get more => _de ? 'Weitere Angaben' : 'More';

  /// Related records section.
  String get related => _de ? 'Verknüpfte Einträge' : 'Related';

  /// Immediate relative timestamp.
  String get justNow => _de ? 'gerade eben' : 'just now';

  /// Relative minute timestamp.
  String minutesAgo(int count) => _de ? 'vor $count Min.' : '${count}m ago';

  /// Relative hour timestamp.
  String hoursAgo(int count) => _de ? 'vor $count Std.' : '${count}h ago';

  /// Relative day timestamp.
  String daysAgo(int count) => _de ? 'vor $count Tagen' : '${count}d ago';

  /// Generic records table label.
  String get records => _de ? 'Einträge' : 'Records';

  /// The plural noun for records inside a sentence, as in "Show 3 records".
  String get recordNoun => _de ? 'Einträge' : 'records';

  /// Empty records state.
  String get noRecords => _de ? 'Keine Einträge vorhanden' : 'No records yet';

  /// Navigation command palette title.
  String get goTo => _de ? 'Gehe zu' : 'Go to';

  /// Command palette accessibility label.
  String get commandBar => _de ? 'Befehlssuche' : 'Command bar';

  /// Placeholder text in the command palette search field.
  String get commandBarPlaceholder =>
      _de ? 'Befehl eingeben…' : 'Type a command…';

  /// Footer hint: arrow keys select a result.
  String get commandBarSelect => _de ? 'Auswählen' : 'Select';

  /// Footer hint: Enter opens the highlighted result.
  String get commandBarOpen => _de ? 'Öffnen' : 'Open';

  /// Footer hint: Escape closes the palette.
  String get commandBarClose => _de ? 'Schließen' : 'Close';

  /// Navigation command group.
  String get navigate => _de ? 'Navigation' : 'Navigate';

  /// Resource navigation group.
  String get resources => _de ? 'Ressourcen' : 'Resources';

  /// Custom page navigation group.
  String get pages => _de ? 'Seiten' : 'Pages';

  /// Boolean true label.
  String get yes => _de ? 'Ja' : 'Yes';

  /// Boolean false label.
  String get no => _de ? 'Nein' : 'No';

  /// Remove a relationship link.
  String get detach => _de ? 'Verknüpfung lösen' : 'Detach';

  /// Default confirmation message.
  String get confirmAction => _de
      ? 'Bitte bestätigen Sie diese Aktion.'
      : 'Please confirm this action.';

  /// Safe placeholder when a field renderer is not configured.
  String get unavailable => _de ? 'Nicht verfügbar' : 'Unavailable';

  /// Noun used by table status and pagination controls.
  String get tableRows => _de ? 'Einträge' : 'rows';

  /// Column visibility menu label.
  String get tableColumns => _de ? 'Spalten' : 'Columns';

  /// Accessible column visibility menu label.
  String get tableManageColumns =>
      _de ? 'Sichtbare Spalten verwalten' : 'Manage visible columns';

  /// Number of records currently rendered in the table.
  String tableRowCount(int count) => _de
      ? '$count ${count == 1 ? 'Eintrag' : 'Einträge'}'
      : '$count ${count == 1 ? 'row' : 'rows'}';

  /// Prefix of the pagination page-size selector.
  String get tablePerPage => _de ? 'Einträge pro Seite' : 'Rows per page';

  /// Accessible pagination container label.
  String get tablePagination =>
      _de ? 'Seitennavigation' : 'Pagination navigation';

  /// Accessible first-page action label.
  String get tableFirstPage => _de ? 'Erste Seite' : 'First page';

  /// Accessible previous-page action label.
  String get tablePreviousPage => _de ? 'Vorherige Seite' : 'Previous page';

  /// Accessible next-page action label.
  String get tableNextPage => _de ? 'Nächste Seite' : 'Next page';

  /// Accessible last-page action label.
  String get tableLastPage => _de ? 'Letzte Seite' : 'Last page';

  /// Accessible numbered-page action label.
  String tablePage(int page) => _de ? 'Seite $page' : 'Page $page';

  /// Range and total displayed by the table pagination.
  String tablePageTotal(int start, int end, int total) {
    if (total == 0) return tableRowCount(0);
    return _de
        ? '$start–$end von $total ${total == 1 ? 'Eintrag' : 'Einträgen'}'
        : 'Showing $start–$end of $total';
  }

  /// Selection count.
  String selectedCount(int count) =>
      _de ? '$count ausgewählt' : '$count selected';

  /// Related-record paging action.
  String loadMore(int count) =>
      _de ? 'Weitere laden ($count)' : 'Load more ($count)';

  /// Notice that a list stops at the most rows a server answers with.
  String showingFirst(int shown, int total) => _de
      ? 'Die ersten $shown von $total Einträgen werden angezeigt.'
      : 'Showing the first $shown of $total.';

  /// Empty related-record state.
  String noRelatedRecords(String label) => _de
      ? 'Noch keine Einträge für $label.'
      : 'No ${label.toLowerCase()} yet.';

  /// Relation picker label.
  String attachLabel(String label) =>
      _de ? '$label verknüpfen' : 'Attach ${label.toLowerCase()}';

  // --8<-- [start:errorMessage]
  /// Displays already mapped domain failures while hiding infrastructure details.
  ///
  /// A configuration, storage, internal or transport failure describes the
  /// deployment rather than the user's request, so it shows the generic
  /// [operationFailed] text and never the message.
  String errorMessage(BeakException error) => switch (error) {
    BeakConfigurationException() ||
    BeakStorageException() ||
    BeakInternalException() ||
    BeakTransportException() => operationFailed,
    _ => error.message,
  };
  // --8<-- [end:errorMessage]

  /// Retry action label.
  String get retry => _de ? 'Erneut versuchen' : 'Retry';

  /// Dashboard navigation label.
  String get dashboard => _de ? 'Übersicht' : 'Dashboard';

  /// Search field label.
  String get search => _de ? 'Suchen' : 'Search';

  /// Dashboard return link.
  String get backToDashboard =>
      _de ? 'Zurück zur Übersicht' : 'Back to dashboard';

  /// Failed picker load message.
  String get failedToLoadOptions => _de
      ? 'Optionen konnten nicht geladen werden.'
      : 'Failed to load options.';

  /// Safe fallback for an operation failure.
  String get operationFailed => _de
      ? 'Die Aktion konnte nicht ausgeführt werden.'
      : 'The operation could not be completed.';

  /// Successful deletion message.
  String get recordDeleted => _de ? 'Eintrag gelöscht.' : 'Record deleted.';

  /// Return to the previous page.
  String get back => _de ? 'Zurück' : 'Back';

  /// Reverts the last change while its undo window is open.
  String get undo => _de ? 'Rückgängig' : 'Undo';

  /// The notification bell and its sheet.
  String get notifications => _de ? 'Benachrichtigungen' : 'Notifications';

  /// Copies a record into a new one.
  String get duplicate => _de ? 'Duplizieren' : 'Duplicate';

  /// Explains the banner shown while commands await their receipts.
  String get pendingActionsNotice => _de
      ? 'Einige Aktionen warten auf Bestätigung. Ihre ursprünglichen Belege werden geprüft, ohne sie erneut zu senden.'
      : 'Some actions are awaiting confirmation. Their original receipts will be checked without resubmitting.';

  /// Re-checks the receipt of an action whose outcome is unknown.
  String checkPendingAction(String label) =>
      _de ? '$label prüfen' : 'Check $label';

  /// Confirmation text before a command runs over the selected records.
  String applyToSelection(String label, int count) => _de
      ? '$label auf $count ausgewählte Einträge anwenden? Jeder Eintrag wird einzeln gespeichert.'
      : 'Apply $label to $count selected records? Each record is saved independently.';

  /// Accessible label of the rail that holds the workspace settings.
  String get workspaceSettings =>
      _de ? 'Arbeitsbereich-Einstellungen' : 'Workspace settings';

  /// Tooltip of the shell's create button, naming the workspace it creates in.
  String createIn(String section) =>
      _de ? 'Erstellen in $section' : '$create in $section';

  /// Form step validation summary.
  String get requiredStep => _de
      ? 'Bitte füllen Sie alle erforderlichen Felder dieses Schritts aus.'
      : 'Please complete the required fields on this step before continuing.';

  /// Title for a create form, using the caller's localized resource label.
  String createTitle(String label) =>
      _de ? '$label erstellen' : 'Create $label';

  /// Title for an edit form, with an optional identifier for legacy layouts.
  String editTitle(String label, [Object? id]) {
    final title = _de ? '$label bearbeiten' : 'Edit $label';
    return id == null ? title : '$title · $id';
  }

  /// Message for an unmatched route.
  String notFoundPath(String path) => _de
      ? 'Die Seite „$path“ wurde nicht gefunden.'
      : 'Page "$path" was not found.';

  /// Heading of the page shown for an unmatched route.
  String get notFoundTitle =>
      _de ? 'Diese Seite gibt es nicht' : "We can't find that page";

  /// Explanation on the page shown for an unmatched route.
  String get notFoundDescription => _de
      ? 'Der Link ist vielleicht veraltet, oder die Seite wurde verschoben oder '
            'gelöscht. Prüfen Sie die Adresse oder suchen Sie, was Sie brauchen.'
      : 'The link may be outdated, or the page was moved or deleted. Check '
            'the address, or search for what you need.';

  /// Heading above the destinations suggested on the not-found page.
  String get notFoundSuggestions => _de
      ? 'Suchen Sie vielleicht eine dieser Seiten?'
      : 'Were you looking for one of these?';

  /// The reference line support can match a not-found report against.
  String notFoundReference(String path, String time) => _de
      ? 'Referenz 404 · $path · $time – geben Sie sie dem Support weiter, wenn '
            'das Problem bleibt.'
      : 'Reference 404 · $path · $time – share this with support if the '
            'problem continues.';

  /// Copies the not-found reference.
  String get copyReference => _de ? 'Referenz kopieren' : 'Copy reference';

  /// Confirms that the reference was copied.
  String get referenceCopied => _de ? 'Referenz kopiert' : 'Reference copied';

  /// Runs the rule unchanged, translating only a reported validation failure.
  String? validate(BeakRule rule, Object? value) {
    final message = rule.validate(value);
    return message == null || !_de ? message : validationMessage(rule);
  }

  /// Question asked before a related record is deleted for good.
  String get deleteRecordQuestion =>
      _de ? 'Diesen Eintrag löschen?' : 'Delete this record?';

  /// Title of the list's filter sheet and its opening button.
  String get allFilters => _de ? 'Alle Filter' : 'All filters';

  /// Switch that shows or hides a list's overview charts.
  String get showCharts => _de ? 'Diagramme anzeigen' : 'Show charts';

  /// Resets every filter and the search of a list.
  String get clearAll => _de ? 'Alle zurücksetzen' : 'Clear all';

  /// Applies the filters staged in the filter sheet.
  String get applyFilters => _de ? 'Filter anwenden' : 'Apply filters';

  /// Applies the filters staged in the sheet and says how many rows match.
  String showMatching(int count, String noun) =>
      _de ? '$count $noun anzeigen' : 'Show $count $noun';

  /// Instruction above the CSV field of an import; [headers] is the
  /// comma-separated header row the import expects.
  String importPasteHint(String headers) => _de
      ? 'Fügen Sie CSV mit diesen Spaltenköpfen ein: $headers.'
      : 'Paste CSV with these headers: $headers.';

  /// Label of the CSV text field of an import.
  String get importCsvData => _de ? 'CSV-Daten' : 'CSV data';

  /// Validates the pasted CSV and shows what an import would do.
  String get importPreview => _de ? 'Import prüfen' : 'Preview import';

  /// Validates a bulk edit and shows what it would change.
  String get importPreviewChanges =>
      _de ? 'Änderungen prüfen' : 'Preview changes';

  /// Notice that the source changed while a batch was under review.
  String get importConfigurationChanged => _de
      ? 'Die Quelle oder die Stapelkonfiguration hat sich geändert. Klären Sie ein unterbrochenes Speichern, bevor Sie eine neue Prüfung beginnen.'
      : 'The source or batch configuration changed. Resolve any interrupted save before starting a new review.';

  /// Discards the review and starts again from the current configuration.
  String get importStartNewReview =>
      _de ? 'Neue Prüfung beginnen' : 'Start new review';

  /// Hint shown while the rows of a partly saved import are corrected.
  String get importCorrectUnsaved => _de
      ? 'Korrigieren Sie nicht gespeicherte Zeilen im CSV. Bereits gespeicherte Zeilen bleiben an ihrer Position und unverändert.'
      : 'Correct unsaved rows in the CSV. Keep already saved rows in their original positions and unchanged.';

  /// Headline of a review: [total] records, [invalid] of them with errors.
  String importSummary(int total, int invalid) => _de
      ? '$total Einträge. $invalid müssen korrigiert werden.'
      : '$total records. $invalid need correction.';

  /// Heading of one reviewed CSV row.
  String importRow(int number) => _de ? 'Zeile $number' : 'Row $number';

  /// A pasted CSV holds no header or no row.
  String get importEmptyCsv => _de
      ? 'Fügen Sie eine CSV-Kopfzeile und mindestens eine Zeile ein.'
      : 'Paste a CSV header and at least one row.';

  /// A CSV header repeats or names a field the import does not declare.
  String get importUnknownHeaders => _de
      ? 'Die CSV-Spaltenüberschriften müssen eindeutig sein und deklarierte Importfelder benennen.'
      : 'CSV headers must be unique declared import fields.';

  /// CSV row [row] holds [actual] cells where the header has [expected].
  String importRowWidth(int row, int actual, int expected) => _de
      ? 'CSV-Zeile $row hat $actual Werte; erwartet werden $expected.'
      : 'CSV row $row has $actual values; expected $expected.';

  /// An imported cell cannot be stored in the field labelled [label].
  String importValueMismatch(String label) =>
      _de ? 'Der Wert passt nicht zu $label.' : 'Value does not match $label.';

  /// An imported whole-number cell holds something else.
  String get importWholeNumber =>
      _de ? 'Geben Sie eine ganze Zahl ein.' : 'Enter a whole number.';

  /// An imported decimal cell holds something other than a finite number.
  String get importFiniteNumber =>
      _de ? 'Geben Sie eine endliche Zahl ein.' : 'Enter a finite number.';

  /// An imported yes/no cell holds something other than `true` or `false`.
  String get importBoolean =>
      _de ? 'Verwenden Sie true oder false.' : 'Use true or false.';

  /// An imported timestamp cell is not ISO-8601.
  String get importTimestamp => _de
      ? 'Verwenden Sie einen ISO-8601-Zeitstempel.'
      : 'Use an ISO-8601 timestamp.';

  /// A pasted CSV is longer than the import accepts.
  String get importTextTooLong => _de
      ? 'Die CSV-Daten überschreiten die Grenze von 2 Millionen Zeichen.'
      : 'CSV exceeds the 2 million character text limit.';

  /// A pasted CSV holds more than [maximumRows] data rows.
  String importTooManyRows(int maximumRows) => _de
      ? 'Der Import überschreitet $maximumRows Datenzeilen.'
      : 'Import exceeds $maximumRows data rows.';

  /// A CSV quote opens or closes in the middle of a cell.
  String get importMalformedQuoting => _de
      ? 'Fehlerhafte Anführungszeichen in den CSV-Daten.'
      : 'Malformed CSV quoting.';

  /// A CSV quoted cell is never closed.
  String get importUnclosedQuote => _de
      ? 'Die CSV-Daten enthalten ein nicht geschlossenes Feld in Anführungszeichen.'
      : 'CSV contains an unclosed quoted field.';

  /// Note that a review lists only its first [shown] records.
  String importShowingFirst(int shown) => _de
      ? 'Die ersten $shown Einträge werden angezeigt. Jeder Eintrag wird vor dem Speichern geprüft.'
      : 'Showing the first $shown records. Every record is validated before submission.';

  /// Note that a batch saves record by record.
  String get importSavesIndividually => _de
      ? 'Einträge werden einzeln gespeichert. Abgeschlossene Einträge bleiben gespeichert, wenn ein späterer fehlschlägt oder Sie anhalten.'
      : 'Records save individually. Completed records stay saved if a later record fails or you stop.';

  /// Starts saving [count] imported records.
  String importSubmit(int count) =>
      _de ? '$count Einträge importieren' : 'Import $count records';

  /// Starts saving [count] updated records.
  String importUpdate(int count) =>
      _de ? '$count Einträge aktualisieren' : 'Update $count records';

  /// Continues an import that stopped part way.
  String get importResume => _de ? 'Import fortsetzen' : 'Resume import';

  /// Continues a bulk edit that stopped part way.
  String get importResumeUpdates =>
      _de ? 'Aktualisierung fortsetzen' : 'Resume updates';

  /// Returns to the CSV to correct the rows that are not saved yet.
  String get importEditRemaining =>
      _de ? 'Verbleibende Zeilen bearbeiten' : 'Edit remaining rows';

  /// Reloads the records of a bulk edit that are not saved yet.
  String get importReloadRemaining =>
      _de ? 'Verbleibende Einträge neu laden' : 'Reload remaining records';

  /// Status while a batch saves.
  String get importWorking => _de ? 'Wird ausgeführt…' : 'Working…';

  /// Stops a running batch once the current record is done.
  String get importStop =>
      _de ? 'Nach dem aktuellen Eintrag anhalten' : 'Stop after current record';

  /// Progress of a batch: [done] of [total] records are saved.
  String importProgress(int done, int total) => _de
      ? '$done von $total Einträgen gespeichert.'
      : '$done of $total records saved.';

  /// Asks the server what became of a batch save whose outcome is unknown.
  String get importCheckInterrupted =>
      _de ? 'Unterbrochenes Speichern prüfen' : 'Check interrupted save';

  /// Opens the form inspector, which lists the fields and values of a form.
  String get formInspect => _de ? 'Formular untersuchen' : 'Inspect form';

  /// Stores the form's current values as a draft.
  String get formSaveDraft => _de ? 'Als Entwurf speichern' : 'Save as draft';

  /// Status of the draft button while the draft is stored.
  String get formSavingDraft =>
      _de ? 'Entwurf wird gespeichert…' : 'Saving draft…';

  /// Line saying when the draft was stored; [time] is already formatted.
  String formDraftSavedAt(String time) =>
      _de ? 'Entwurf gespeichert $time' : 'Draft saved $time';

  /// Applies the columns chosen in the column sheet.
  String get applyColumns => _de ? 'Spalten übernehmen' : 'Apply columns';

  /// Placeholder of a list's search field.
  String get searchPlaceholder => _de ? 'Suchen…' : 'Search…';

  /// Selector of the views saved for a list.
  String get savedViews => _de ? 'Gespeicherte Ansichten' : 'Saved views';

  /// Saves the current list choices as a named view.
  String get saveView => _de ? 'Ansicht speichern' : 'Save view';

  /// Saves the staged filters as a named view.
  String get saveAsView => _de ? 'Als Ansicht speichern' : 'Save as view';

  /// Drops a bookmarked list state that cannot be restored.
  String get resetView => _de ? 'Ansicht zurücksetzen' : 'Reset view';

  /// Overflow menu of a table row's actions.
  String get recordActions => _de ? 'Eintragsaktionen' : 'Record actions';

  /// Invoice line items heading.
  String get invoiceLineItems => _de ? 'Positionen' : 'Line items';

  /// Invoice totals heading.
  String get invoiceTotals => _de ? 'Summen' : 'Totals';

  /// Invoice sender heading.
  String get invoiceFrom => _de ? 'Von' : 'From';

  /// Invoice recipient heading.
  String get invoiceTo => _de ? 'An' : 'To';

  /// Accessible label of a carousel block.
  String get carousel => _de ? 'Karussell' : 'Carousel';

  /// Accessible label of a timeline block.
  String get timeline => _de ? 'Zeitverlauf' : 'Timeline';

  /// Accessible label of a gallery block.
  String get gallery => _de ? 'Galerie' : 'Gallery';

  /// Summary switch that shows the chart.
  String get chartView => _de ? 'Diagramm' : 'Chart view';

  /// Summary switch that shows the table.
  String get tableView => _de ? 'Tabelle' : 'Table view';

  /// Opens the filters a quick-filter row does not show.
  String get moreFilters => _de ? 'Weitere Filter' : 'More filters';

  /// Translates declarative rule failures while retaining custom pattern text.
  String validationMessage(BeakRule rule) => switch (rule) {
    BeakFutureDate() => _de ? 'Muss in der Zukunft liegen.' : rule.message,
    BeakRequired() =>
      _de ? 'Dieses Feld ist erforderlich.' : 'This field is required.',
    BeakEmail() =>
      _de
          ? 'Bitte geben Sie eine gültige E-Mail-Adresse ein.'
          : 'Enter a valid email address.',
    BeakUrl() =>
      _de ? 'Bitte geben Sie eine gültige URL ein.' : 'Enter a valid URL.',
    BeakMin(:final min) =>
      _de ? 'Der Wert muss mindestens $min sein.' : 'Must be at least $min.',
    BeakMax(:final max) =>
      _de ? 'Der Wert darf höchstens $max sein.' : 'Must be at most $max.',
    BeakMinLength(:final minLength) =>
      _de
          ? 'Mindestens $minLength Zeichen erforderlich.'
          : 'Must be at least $minLength characters.',
    BeakMaxLength(:final maxLength) =>
      _de
          ? 'Höchstens $maxLength Zeichen erlaubt.'
          : 'Must be at most $maxLength characters.',
    BeakPattern(:final message) =>
      message ??
          (_de
              ? 'Bitte verwenden Sie das erwartete Format.'
              : 'Must match the expected format.'),
    BeakInList() =>
      _de
          ? 'Bitte wählen Sie einen gültigen Wert aus.'
          : 'Select an allowed value.',
    BeakMaxFileSize(:final maxSizeInBytes) =>
      _de
          ? 'Die Datei darf höchstens $maxSizeInBytes Bytes groß sein.'
          : 'File must be at most $maxSizeInBytes bytes.',
    BeakAllowedFileTypes(:final allowedTypes) =>
      _de
          ? 'Erlaubte Dateitypen: ${allowedTypes.map((type) => type.extensions.first).join(', ')}.'
          : 'Allowed file types: ${allowedTypes.map((type) => type.extensions.first).join(', ')}.',
  };
}

final class _BeakLocalizationsDelegate
    extends LocalizationsDelegate<BeakLocalizations> {
  const _BeakLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => BeakLocalizations.supportedLocales.any(
    (supported) => supported.languageCode == locale.languageCode,
  );

  @override
  Future<BeakLocalizations> load(Locale locale) =>
      SynchronousFuture(BeakLocalizations(locale));

  @override
  bool shouldReload(_BeakLocalizationsDelegate old) => false;
}
