import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_meal_diet_filter.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_images_preference_provider.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_vegetarian_status_provider.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_meal_diet_tag.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_images.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MealBottomModal extends ConsumerWidget {
  final CalendarEntry entry;
  const MealBottomModal({super.key, required this.entry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showMealImages = ref.watch(showMealImagesProvider);
    final vegetarianStatus = watchMealVegetarianStatus(ref, entry);
    final hasImages = (entry.imageUrls?.isNotEmpty ?? false) ||
        (entry.imagePaths?.isNotEmpty ?? false);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showMealImages && hasImages)
          BottomModalImages(
            entry: entry,
            layout: BottomModalImagesLayout.single,
          ),
        BottomModalText(
          entry: entry,
          titleSuffix: vegetarianStatus == MealVegetarianStatus.unknown
              ? null
              : CalendarMealDietTag(
                  status: vegetarianStatus,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  large: true,
                ),
        ),
      ],
    );
  }
}
