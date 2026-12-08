import 'dart:typed_data';

import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/beak_frontend.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/panel_fixtures.dart';

const _title = BeakScalarField<String>(
  model: ArticleModel(),
  column: ArticleColumns.title,
);
const _avatar = BeakScalarField<String>(
  model: ArticleModel(),
  column: ArticleColumns.avatar,
);

/// The storage errors a session's uploads report follow the session language.
void main() {
  test('a failed upload is reported in the session language', () async {
    final session = BeakFormSession(
      model: const ArticleModel(),
      dataSource: FakeDataSource(),
      uploader: _FailingUploads(),
      layout: BeakFormLayout(children: [_title.input(), _avatar.input()]),
      strings: () => const BeakLocalizations(Locale('de')),
    );
    addTearDown(session.dispose);
    session.root.set(_title, 'Entwurf');
    final staged = await session.uploader!.upload(
      'articles',
      'avatar',
      BeakUpload(
        filename: 'a.png',
        mimeType: 'image/png',
        bytes: Uint8List.fromList([1, 2]),
      ),
    );
    session.root.set(_avatar, staged.key);

    expect(await session.save(), isNull);

    expect(
      session.error.value,
      isA<BeakStorageException>().having(
        (error) => error.message,
        'message',
        'Die Datei konnte nicht hochgeladen werden. '
            'Bitte versuchen Sie es erneut.',
      ),
    );
  });
}

final class _FailingUploads implements BeakUploadClient {
  @override
  Future<BeakStoredFile> upload(
    String table,
    String columnKey,
    BeakUpload file,
  ) async => throw Exception('bucket offline');
}
