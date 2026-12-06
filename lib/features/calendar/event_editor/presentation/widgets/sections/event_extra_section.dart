import 'package:flutter/material.dart';

import '../event_form_island.dart';
import 'event_form_text_field.dart';

/// Beschreibung und Notiz am Ende des Formulars (wie Notizen im Apple-Kalender).
class EventExtraSection extends StatelessWidget {
  const EventExtraSection({
    super.key,
    required this.descriptionController,
    required this.noteController,
  });

  final TextEditingController descriptionController;
  final TextEditingController noteController;

  @override
  Widget build(BuildContext context) {
    return EventFormIsland(
      header: 'Details',
      children: [
        EventFormTextField(
          hint: 'Beschreibung',
          controller: descriptionController,
          minLines: 3,
          maxLines: 8,
          textInputAction: TextInputAction.newline,
        ),
        EventFormTextField(
          hint: 'Notiz',
          controller: noteController,
          minLines: 2,
          maxLines: 6,
          textInputAction: TextInputAction.newline,
        ),
      ],
    );
  }
}
