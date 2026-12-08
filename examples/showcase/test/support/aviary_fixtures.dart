import 'package:beak/testing.dart';
import 'package:beak/beak.dart';
import 'package:showcase/beak/registry.g.dart';
import 'package:showcase/resources/assets/models/asset.dart';
import 'package:showcase/resources/candles/models/price_candle.dart';
import 'package:showcase/resources/faqs/models/faq.dart';
import 'package:showcase/resources/habitats/models/habitat.dart';
import 'package:showcase/resources/invoices/models/invoice.dart';
import 'package:showcase/resources/invoices/models/invoice_item.dart';
import 'package:showcase/resources/keepers/models/keeper.dart';
import 'package:showcase/resources/messages/models/message.dart';
import 'package:showcase/resources/plans/models/plan.dart';
import 'package:showcase/resources/plans/models/plan_perk.dart';
import 'package:showcase/resources/sightings/models/sighting.dart';
import 'package:showcase/resources/specimens/models/specimen.dart';
import 'package:showcase/resources/tasks/models/task.dart';
import 'package:showcase/seeders/aviary_ids.dart';

/// An in-memory source holding a few rows of every model the pages read.
///
/// Rows come from [BeakRecordFactory], which derives a valid value for every
/// column from the model itself, so the fixture cannot drift from the schema.
/// Only what a page looks up by identity, or groups by, is overridden.
InMemoryBeakDataSource aviarySource() {
  final factory = BeakRecordFactory();
  final source = InMemoryBeakDataSource(registry: buildBeakRegistry());
  final now = DateTime.now().toUtc();

  List<BeakRecord> rows(
    BeakModel model,
    int count,
    List<BeakFieldValue> Function(int index) overrides,
  ) => [
    for (var index = 0; index < count; index++)
      factory.build(model, overrides: overrides(index)),
  ];

  const keeperIds = [
    AviaryIds.ada,
    AviaryIds.linus,
    AviaryIds.grace,
    AviaryIds.tim,
  ];
  const keeperNames = ['Ada Wing', 'Linus Talon', 'Grace Beak', 'Tim Plume'];
  const habitatIds = [
    AviaryIds.rainforest,
    AviaryIds.outback,
    AviaryIds.savanna,
    AviaryIds.cliffs,
    AviaryIds.cloudForest,
    AviaryIds.wetlands,
  ];
  const countries = ['BR', 'AU', 'ZA', 'NZ', 'PE', 'IN'];
  // Short, because the test font is as wide as it is tall and a pie chart
  // keeps its legend to one row.
  const habitatNames = [
    'Canopy',
    'Outback',
    'Savanna',
    'Cliffs',
    'Cloud',
    'Wetlands',
  ];

  source
    ..seed(
      const KeeperModel(),
      rows(
        const KeeperModel(),
        keeperIds.length,
        (index) => [
          KeeperModel.id.to(keeperIds[index]),
          KeeperModel.name.to(keeperNames[index]),
          KeeperModel.email.to(
            '${keeperNames[index].split(' ').first.toLowerCase()}'
            '@aviary.example',
          ),
          KeeperModel.bio.to('Looks after the ${habitatNames[index]}.'),
          KeeperModel.avatar.to(null),
        ],
      ),
    )
    ..seed(
      const HabitatModel(),
      rows(
        const HabitatModel(),
        habitatIds.length,
        (index) => [
          HabitatModel.id.to(habitatIds[index]),
          HabitatModel.name.to(habitatNames[index]),
          HabitatModel.countryCode.to(countries[index]),
          HabitatModel.capacity.to(20 + index * 5),
          HabitatModel.latitude.to(-20.0 + index * 10),
          HabitatModel.longitude.to(-60.0 + index * 25),
        ],
      ),
    )
    ..seed(
      const SpecimenModel(),
      rows(
        const SpecimenModel(),
        8,
        (index) => [
          SpecimenModel.id.to('specimen-$index'),
          SpecimenModel.habitatId.to(habitatIds[index % habitatIds.length]),
          SpecimenModel.bandCode.to('AV-${1000 + index}'),
          SpecimenModel.photo.to(null),
          SpecimenModel.healthCertificate.to(null),
        ],
      ),
    )
    ..seed(
      const TaskModel(),
      rows(
        const TaskModel(),
        9,
        (index) => [
          TaskModel.status.to(
            TaskStatus.values[index % TaskStatus.values.length],
          ),
          TaskModel.startsAt.to(now.add(Duration(hours: index * 5 - 20))),
          TaskModel.endsAt.to(now.add(Duration(hours: index * 5 - 18))),
          TaskModel.assigneeId.to(keeperIds[index % keeperIds.length]),
        ],
      ),
    )
    ..seed(
      const SightingModel(),
      rows(
        const SightingModel(),
        28,
        (index) => [
          SightingModel.spottedOn.to(DateTime.utc(2026, 9, 1 + index)),
          SightingModel.birdsSeen.to(15 + (index * 7) % 23),
          SightingModel.habitatId.to(null),
        ],
      ),
    )
    ..seed(
      const PriceCandleModel(),
      rows(
        const PriceCandleModel(),
        8,
        (index) => [
          PriceCandleModel.tradedOn.to(DateTime.utc(2026, 9, 1 + index)),
          PriceCandleModel.open.to(4.0 + index * 0.1),
          PriceCandleModel.high.to(4.6 + index * 0.1),
          PriceCandleModel.low.to(3.8 + index * 0.1),
          PriceCandleModel.close.to(4.3 + index * 0.1),
        ],
      ),
    )
    ..seed(
      const MessageModel(),
      rows(
        const MessageModel(),
        4,
        (index) => [
          MessageModel.isMine.to(index.isOdd),
          MessageModel.isRead.to(index < 2),
          MessageModel.sentAt.to(now.subtract(Duration(hours: 10 - index))),
        ],
      ),
    )
    ..seed(
      const AssetModel(),
      rows(
        const AssetModel(),
        9,
        (index) => [
          AssetModel.collection.to(AssetCollection.values[index % 4]),
          AssetModel.isFolder.to(index == 3),
          AssetModel.position.to(index),
          AssetModel.url.to('assets/photos/aviary-${index % 6 + 1}.jpg'),
        ],
      ),
    )
    ..seed(const InvoiceModel(), [
      factory.build(
        const InvoiceModel(),
        overrides: [
          InvoiceModel.id.to(AviaryIds.invoice),
          InvoiceModel.orderedById.to(AviaryIds.linus),
        ],
      ),
    ])
    ..seed(
      const InvoiceItemModel(),
      rows(
        const InvoiceItemModel(),
        3,
        (_) => [InvoiceItemModel.invoiceId.to(AviaryIds.invoice)],
      ),
    )
    ..seed(
      const PlanModel(),
      rows(
        const PlanModel(),
        3,
        (index) => [
          PlanModel.id.to('plan-$index'),
          PlanModel.featured.to(index == 1),
          PlanModel.monthlyPrice.to(5.0 + index * 10),
          PlanModel.yearlyPrice.to(50.0 + index * 100),
        ],
      ),
    )
    ..seed(
      const PlanPerkModel(),
      rows(
        const PlanPerkModel(),
        6,
        (index) => [PlanPerkModel.planId.to('plan-${index % 3}')],
      ),
    )
    ..seed(
      const FaqModel(),
      rows(
        const FaqModel(),
        4,
        (index) => [
          FaqModel.category.to(index.isEven ? 'Visiting' : 'Sponsoring'),
          FaqModel.position.to(index),
        ],
      ),
    );
  return source;
}
