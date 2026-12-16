import 'package:campus_flutter/base/extensions/base_64_decode_image_data.dart';
import 'package:campus_flutter/base/util/card_with_padding.dart';
import 'package:campus_flutter/studentCardComponent/model/employee_card.dart';
import 'package:campus_flutter/studentCardComponent/views/card_title_view.dart';
import 'package:campus_flutter/studentCardComponent/views/student_card_validity_badge.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

/// The face of the staff ID. Expects a card with [EmployeeCardStatus.ok].
class EmployeeInformationView extends StatelessWidget {
  const EmployeeInformationView({super.key, required this.card});

  final EmployeeCard card;

  @override
  Widget build(BuildContext context) {
    return CardWithPadding(
      child: Column(
        children: [
          const SizedBox(height: 10),
          CardTitleView(title: context.tr("digitalEmployeeCard")),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: _photo()),
              const SizedBox(width: 20),
              Expanded(flex: 2, child: _details(context)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: _validity(context)),
              const SizedBox(width: 12),
              CardValidityBadge(validityAt: card.validityAt),
            ],
          ),
        ],
      ),
    );
  }

  Widget _photo() {
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(4.0)),
      child: Image.memory(base64DecodeImageData(card.image!)),
    );
  }

  Widget _details(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          card.name!,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
        ),
        // Labels above values: the German words are too long for two columns.
        if (card.organisations.isNotEmpty)
          ..._entry(context.tr("facility"), card.organisations.join("\n")),
        if (card.tumId case final tumId?)
          ..._entry(context.tr("tumKennung"), tumId),
      ],
    );
  }

  List<Widget> _entry(String label, String value) => [
    const SizedBox(height: 8),
    Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
    Text(value),
  ];

  Widget _validity(BuildContext context) {
    final end = card.validUntil;
    return Text(
      end == null
          ? context.tr("validForEmployment")
          : "${context.tr("validUntil")}: ${DateFormat("dd.MM.yyyy", "de").format(end)}",
      style: Theme.of(context).textTheme.bodyLarge
          ?.copyWith(fontWeight: FontWeight.bold),
    );
  }
}
