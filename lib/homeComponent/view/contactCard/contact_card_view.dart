import 'package:auto_size_text/auto_size_text.dart';
import 'package:campus_flutter/base/enums/device.dart';
import 'package:campus_flutter/base/extensions/base_64_decode_image_data.dart';
import 'package:campus_flutter/base/services/device_type_service.dart';
import 'package:campus_flutter/base/util/delayed_loading_indicator.dart';
import 'package:campus_flutter/homeComponent/view/contactCard/contact_card_loading_view.dart';
import 'package:campus_flutter/navigation_service.dart';
import 'package:campus_flutter/personComponent/model/personDetails/person_details.dart';
import 'package:campus_flutter/personComponent/model/profile/profile.dart';
import 'package:campus_flutter/personComponent/viewModel/person_details_viewmodel.dart';
import 'package:campus_flutter/settingsComponent/views/settings_view.dart';
import 'package:campus_flutter/studentCardComponent/model/card_availability.dart';
import 'package:campus_flutter/studentCardComponent/model/employee_card.dart';
import 'package:campus_flutter/studentCardComponent/viewModel/employee_card_viewmodel.dart';
import 'package:campus_flutter/studentCardComponent/viewModel/student_card_viewmodel.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const double contactImageSize = 100;

class ContactCardView extends ConsumerStatefulWidget {
  const ContactCardView({super.key, required this.profile});

  final Profile profile;

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _ContactCardViewState();
}

class _ContactCardViewState extends ConsumerState<ContactCardView>
    with WidgetsBindingObserver {
  @override
  void initState() {
    WidgetsBinding.instance.addObserver(this);
    ref.read(profileDetailsViewModel).fetch(false);
    super.initState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The staff photo may have become too old while the app was suspended.
    if (state == AppLifecycleState.resumed) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  build(BuildContext context) {
    return StreamBuilder(
      stream: ref.watch(profileDetailsViewModel).personDetails,
      builder: (context, snapshot) {
        if (snapshot.hasData || snapshot.hasError) {
          return InkWell(
            onTap: () => NavigationService.openStudentCardSheet(context),
            child: contactInfo(snapshot.data, widget.profile),
          );
        } else {
          return DelayedLoadingIndicator(
            name: context.tr("personalData"),
            alternativeLoadingIndicator: const ContactCardLoadingView(),
            delayWidget: Container(),
          );
        }
      },
    );
  }

  Widget contactInfo(PersonDetails? data, Profile profile) {
    return Padding(
      padding: const EdgeInsets.all(10.0),
      child: Row(
        children: [
          profilePicture(data),
          const Padding(padding: EdgeInsets.only(left: 15)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (DeviceService.getType(context) == Device.phone)
                  _cardsLabel(),
                Text(
                  data?.fullName ?? profile.fullName,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                if (data != null) AutoSizeText(data.email, maxLines: 1),
                if (profile.tumID != null) Text(profile.tumID!),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Names the cards behind this tile.
  Widget _cardsLabel() {
    return _withCards((studentImage, employee) {
      final label = employee == null
          ? "StudentCard"
          : studentImage != null
          ? context.tr("cardsLabel")
          : context.tr("digitalEmployeeCard");
      return Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Colors.grey, fontWeight: FontWeight.w700),
      );
    });
  }

  /// [builder] gets the photo of the student card and the visible staff card.
  Widget _withCards(
    Widget Function(String? studentImage, EmployeeCard? employee) builder,
  ) {
    return StreamBuilder(
      stream: ref.watch(studentCardViewModel).studentCard,
      builder: (context, student) => StreamBuilder(
        stream: ref.watch(employeeCardViewModel).employeeCard,
        builder: (context, employee) => builder(
          student.data?.firstOrNull?.image,
          visibleEmployeeCard(employee.data),
        ),
      ),
    );
  }

  Widget profilePicture(PersonDetails? data) {
    if (ref.read(showStudentCardPicture)) {
      return _withCards((studentImage, employee) {
        final fetched = ref.read(employeeCardViewModel).lastFetched.value;
        final employeeImage = isEmployeeCardStale(fetched, DateTime.now())
            ? null
            : employee?.image;
        return image(studentImage ?? employeeImage);
      });
    } else {
      return image(data?.imageData);
    }
  }

  Widget image(String? imageData) {
    return CircleAvatar(
      backgroundImage: provideImage(imageData),
      backgroundColor: Theme.of(context).cardTheme.color,
      radius: contactImageSize / 2,
    );
  }

  ImageProvider<Object> provideImage(String? imageData) {
    if (imageData != null) {
      return Image.memory(base64DecodeImageData(imageData)).image;
    } else {
      return const AssetImage(
        'assets/images/placeholders/portrait_placeholder.png',
      );
    }
  }
}
