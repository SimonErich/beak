import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../../support/beak_cli_internals.dart';

void main() {
  group('yamlScalar', () {
    test('leaves a value plain when it reads back as itself', () {
      for (final value in const [
        'packages/beak',
        'v0.9.0',
        'https://github.com/SimonErich/beak.git',
        '/srv/beak/packages/beak',
        'Acme Admin',
      ]) {
        expect(yamlScalar(value), value, reason: value);
      }
    });

    test('quotes a value YAML would read differently, and it reads back', () {
      for (final value in const [
        '/srv/my beak: #1/packages/beak',
        '1.0',
        'true',
        'Null',
        ' padded ',
        '',
        "it's: here",
        '[list]',
        '*alias',
      ]) {
        final String scalar = yamlScalar(value);
        expect(scalar, startsWith("'"), reason: value);
        expect(loadYaml('key: $scalar'), {'key': value}, reason: value);
      }
    });
  });

  group('BeakDependency.pubspecEntry', () {
    test('git: the repository at the ref, under packages/', () {
      expect(
        const BeakGitDependency('main').pubspecEntry('beak', indent: 4),
        '    git:\n'
        '      url: https://github.com/SimonErich/beak.git\n'
        '      ref: main\n'
        '      path: packages/beak\n',
      );
    });

    test('git: a ref YAML reads as a number stays a string', () {
      expect(loadYaml(const BeakGitDependency('1.0').pubspecEntry('beak')), {
        'git': {
          'url': BeakGitDependency.url,
          'ref': '1.0',
          'path': 'packages/beak',
        },
      });
    });

    test('path: the package inside the checkout', () {
      expect(
        const BeakPathDependency('/srv/beak').pubspecEntry('beak'),
        'path: /srv/beak/packages/beak\n',
      );
    });
  });

  test('beak.yaml opens with the title of the package and the API origin', () {
    final BeakProjectConfig config = BeakProjectConfig.parse(
      beakYamlPreamble('acme_admin'),
      packageName: 'acme_admin',
    );

    expect(config.name, 'Acme Admin');
    expect(config.api.baseUrl, BeakApiSettings.defaultBaseUrl);
  });

  test('the .gitignore lines without lib/main.dart are what beak eject main '
      'leaves of them', () {
    expect(
      beakGitignoreLines(ignoresMain: false),
      EjectCommand.withoutMainIgnore(beakGitignoreLines(ignoresMain: true)),
    );
    expect(
      beakGitignoreLines(ignoresMain: true),
      contains('\n/lib/main.dart\n'),
    );
  });
}
