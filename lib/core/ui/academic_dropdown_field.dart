import 'package:flutter/material.dart';

/// Reusable labeled dropdown matching Kotlin `core/ui/AcademicDropdownField.kt`.
class AcademicDropdownField extends StatelessWidget {
  const AcademicDropdownField({
    super.key,
    required this.label,
    required this.selectedValue,
    required this.options,
    required this.onOptionSelected,
    this.placeholder = 'اختر من القائمة',
  });

  final String label;
  final String? selectedValue;
  final List<({String id, String title})> options;
  final ValueChanged<String> onOptionSelected;
  final String placeholder;

  @override
  Widget build(BuildContext context) {
    final validSelected = options.any((o) => o.id == selectedValue)
        ? selectedValue
        : null;

    return DropdownButtonFormField<String>(
      initialValue: validSelected,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        hintText: placeholder,
      ),
      items: options
          .map(
            (opt) => DropdownMenuItem<String>(
              value: opt.id,
              child: Text(
                opt.title,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: options.isEmpty
          ? null
          : (value) {
              if (value != null) onOptionSelected(value);
            },
    );
  }
}
