# beak_storage_s3

The storage driver that keeps Beak's uploads in an S3 bucket: AWS S3, MinIO or
anything else that speaks the S3 API. Without it, uploads go to a folder next to
the server, which is fine on a laptop and wrong behind a load balancer.

Part of [Beak](https://github.com/SimonErich/beak), a configuration-driven
admin-panel framework for Dart and Flutter. Pure Dart, server side only.

## Use it in an app

Three steps: depend on the package, register the driver, pick it with
environment variables.

**1. Depend on it.** `beak_backend` depends on no driver package on purpose, so
a server that never uploads to S3 does not carry this one. Add it next to
`beak`:

```yaml
dependencies:
  beak_storage_s3:
    git:
      url: https://github.com/SimonErich/beak.git
      ref: v0.9.0
      path: packages/beak_storage_s3
```

Until the `v0.9.0` tag exists, use `path:` to a checkout or another `ref:`.

**2. Register the driver** in `lib/server.dart`. `beak prepare` finds
`beakStorageRegistry()` and hands it to the generated server host; the file
needs no `beakServer` function for this. This block is illustrative, and every
name in it is real:

```dart title="lib/server.dart"
import 'package:beak/server.dart';
import 'package:beak_storage_s3/beak_storage_s3.dart';

/// The storage drivers this app can resolve.
BeakStorageRegistry beakStorageRegistry() {
  final registry = createDefaultStorageRegistry();
  registerS3Storage(registry);
  return registry;
}
```

`registerS3Storage` adds one factory; `operationTimeout` bounds each request
the driver sends (two minutes by default):

```dart title="packages/beak_storage_s3/lib/src/s3_storage_driver.dart"
void registerS3Storage(
  BeakStorageRegistry registry, {
  Duration operationTimeout = HttpS3ObjectClient.defaultOperationTimeout,
}) {
  registry.register(
    's3',
    (config) =>
        S3StorageDriver.fromConfig(config, operationTimeout: operationTimeout),
  );
}
```

**3. Select it** in `.env` or the process environment. `BEAK_STORAGE_DRIVER=s3`
requires the endpoint, bucket, access key, secret key and region, and a missing
one fails at boot with its name. `BEAK_S3_USE_PATH_STYLE` is optional and
defaults to virtual-host addressing, and `BEAK_S3_PUBLIC_BASE_URL` (also
optional) names the address browsers read files from when a CDN sits in front.
`BEAK_S3_OPERATION_TIMEOUT_SECONDS` (optional, default 120) bounds each request:

```bash
BEAK_STORAGE_DRIVER=s3
BEAK_S3_ENDPOINT=http://localhost:29000
BEAK_S3_BUCKET=beak-uploads
BEAK_S3_ACCESS_KEY=beak
BEAK_S3_SECRET_KEY=beaksecret
BEAK_S3_REGION=us-east-1
BEAK_S3_USE_PATH_STYLE=true
```

Those are the values of `.env.example` in the Beak repository, which match the
MinIO in its `docker-compose.yml` (`melos run up`). Selecting `s3` without step 2
fails at boot and names the registered drivers:

```console
$ dart run bin/serve.dart
BeakConfigurationException(configuration): No storage driver is registered for "s3". Registered drivers: memory, local.
```

## Use it on its own

Every image and file column uploads through a `BeakStorageDriver`, and nothing
stops a script from using one directly:

```dart
import 'package:beak_core/beak_core.dart';
import 'package:beak_storage_s3/beak_storage_s3.dart';

final registry = BeakStorageRegistry();
registerS3Storage(registry);

final driver = registry.resolve(BeakS3Config(
  endpoint: Uri.parse('http://localhost:29000'),
  bucket: 'uploads',
  accessKey: 'minioadmin',
  secretKey: 'minioadmin',
  region: 'us-east-1',
  usePathStyle: true, // MinIO needs path-style addressing
));

final stored = await driver.put(upload, path: 'products');
final signed = await driver.url(stored.key, expiresIn: const Duration(hours: 1));
```

`example/beak_storage_s3_example.dart` does the same with the bucket the
`BEAK_S3_*` variables name.

`BeakS3Config`, `BeakStorageRegistry`, `BeakUpload`, `BeakStoredFile` and
`BeakStorageException` come from `beak_core`.

## What the driver does

| Call | Behavior |
| --- | --- |
| `put(upload, path:)` | Stores the bytes under `path/filename` with the upload's content type and returns a `BeakStoredFile` (key, URL, size, MIME type). A type a browser would run (HTML, XHTML, SVG, XML, JavaScript) is stored as `application/octet-stream` with `Content-Disposition: attachment`, so the bucket serves it as a download; the returned `BeakStoredFile` keeps the declared type. |
| `get(key)` | Returns the bytes. A missing object is a `BeakStorageException`. |
| `delete(key)` | Checks the object exists, then removes it. Deleting an absent file is an error, unlike S3's own idempotent delete. |
| `url(key)` | The public URL: `BeakS3Config.publicBaseUrl` when set (a CDN, say), else `endpoint/bucket/key` with `usePathStyle`, else `bucket.host/key`. |
| `url(key, expiresIn:)` | A presigned GET URL that expires, unless `publicBaseUrl` is set: that address wins, because a presigned link would name the bucket endpoint. `expiresIn` is held to what S3 accepts, one second to seven days. |
| `exists(key)` | Whether an object is stored under the key. |

Every key is validated, and every client or transport failure is wrapped in a
`BeakStorageException` (`S3 put failed for "products/a.png": ...`), so no raw S3
error crosses the driver.

## Test against a fake

`S3ObjectClient` is the wire seam: five methods (`putObject`, `getObject`,
`removeObject`, `objectExists`, `presignedGetUrl`). Production uses
`HttpS3ObjectClient` (S3's REST API over `package:http`, signed with AWS
Signature Version 4), tests substitute their own:

```dart
final driver = S3StorageDriver(config, client: FakeS3ObjectClient());
```

The suite in this package does that, and adds a live MinIO suite tagged `e2e`
(`melos run up`, then `melos run test-e2e`).

## Limits

- **One request per object.** `put` sends the file in a single `PUT`, which S3
  accepts up to 5 GiB. An upload is held in memory whole either way, so
  `maxSizeInBytes` on the column is the limit that matters.
- **`HEAD` cannot tell a missing bucket from a missing key.** S3 answers both
  with a bodyless `404`, so `exists` returns `false` for either. `get` and
  `put` see the error document and report `NoSuchBucket` by name.
- **Upload links are signed for an hour.** Beak's upload route asks for a link
  that expires after `signedUrlLifetime` (default one hour), so a private bucket
  is readable through it. With `publicBaseUrl` set, that address is returned
  instead.
- **`BEAK_S3_PUBLIC_BASE_URL` sets `publicBaseUrl`.** A CDN in front of the
  bucket needs no code.
- **Every request has a deadline.** `HttpS3ObjectClient` aborts a request that
  has not fully answered within `operationTimeout` (two minutes by default,
  upload included) and the driver reports it as a `BeakStorageException`, so a
  stalled endpoint cannot hold an upload open. Raise it with
  `registerS3Storage(registry, operationTimeout: ...)` when columns accept large
  files over a slow link.
- **The content type is the client's word.** Only the active types above are
  rewritten. The bucket serves everything else with the type the upload
  declared, so list `allowedTypes` on file columns.
- **Storage failures stay on the server.** This driver's message ends with the
  client's own error text, which can name the endpoint or the bucket. Over HTTP
  the caller only sees `File storage failed.`, and the full message goes to
  `onUnexpectedError`.

## Continue reading

- [Files and storage columns](https://simonerich.github.io/beak/models/files-and-storage-columns/): the columns that upload through a driver.
- [Custom storage drivers](https://simonerich.github.io/beak/extending/custom-storage-drivers/): registering a shipped driver and writing your own.
- [Environment and config](https://simonerich.github.io/beak/shipping/environment-and-config/): every variable, including `BEAK_STORAGE_DRIVER`.
- [Storage internals](https://simonerich.github.io/beak/architecture/storage-internals/): how the registry resolves a config.

## Status

Pre-1.0 and versioned in lockstep with the other `beak_*` packages (0.9.0). Not on pub.dev yet: depend on it from git with `ref: v0.9.0` once that tag exists, or from a checkout with `path:`. What changed: the [root changelog](https://github.com/SimonErich/beak/blob/main/CHANGELOG.md). Contributing: [CONTRIBUTING.md](https://github.com/SimonErich/beak/blob/main/CONTRIBUTING.md).

## License

Apache-2.0 © Marqably GmbH. See [LICENSE](https://github.com/SimonErich/beak/blob/main/LICENSE).
