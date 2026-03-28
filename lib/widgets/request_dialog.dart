import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';

class RequestDialog extends StatefulWidget {
  final String peerName;
  final String skillName;

  const RequestDialog({
    super.key,
    required this.peerName,
    required this.skillName,
  });

  @override
  State<RequestDialog> createState() => _RequestDialogState();
}

class _RequestDialogState extends State<RequestDialog> {
  int _durationDays = 1;
  final List<DateTime> _selectedDates = [];
  final _durationController = TextEditingController(text: '1');

  void _onDurationChanged(String value) {
    final days = int.tryParse(value);
    if (days != null && days > 0) {
      setState(() {
        _durationDays = days;
        // Reset selection if duration changes to avoid mismatch
        _selectedDates.clear();
      });
    }
  }

  Future<void> _selectDates() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final lastSelectableDay = DateUtils.dateOnly(
      DateTime.now().add(const Duration(days: 90)),
    );

    if (_durationDays == 1) {
      final DateTime? picked = await showDatePicker(
        context: context,
        initialDate: today,
        firstDate: today,
        lastDate: lastSelectableDay,
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(primary: AppColors.primary),
            ),
            child: child!,
          );
        },
      );

      if (picked != null) {
        setState(() {
          _selectedDates.clear();
          _selectedDates.add(picked);
        });
      }
    } else {
      final DateTimeRange? picked = await showDateRangePicker(
        context: context,
        firstDate: today,
        lastDate: lastSelectableDay,
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(primary: AppColors.primary),
            ),
            child: child!,
          );
        },
      );

      if (picked != null) {
        final durationInDays = picked.end.difference(picked.start).inDays + 1;
        if (durationInDays != _durationDays) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Selected range is $durationInDays days, but you specified $_durationDays days. Please select exactly $_durationDays days.',
                ),
              ),
            );
          }
          return;
        }

        setState(() {
          _selectedDates.clear();
          // Populate the list with all dates in the range
          for (int i = 0; i < _durationDays; i++) {
            _selectedDates.add(picked.start.add(Duration(days: i)));
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _durationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String dateRangeText = 'No dates selected';
    if (_selectedDates.isNotEmpty) {
      if (_selectedDates.length == 1) {
        dateRangeText = DateFormat('MMM d, yyyy').format(_selectedDates.first);
      } else {
        dateRangeText =
            '${DateFormat('MMM d').format(_selectedDates.first)} to ${DateFormat('MMM d, yyyy').format(_selectedDates.last)}';
      }
    }

    return AlertDialog(
      title: Text('Request Session with ${widget.peerName}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Skill: ${widget.skillName}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _durationController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Number of Days',
                border: OutlineInputBorder(),
                hintText: 'Enter duration in days',
              ),
              onChanged: _onDurationChanged,
            ),
            const SizedBox(height: 24),
            Text(
              'Selected Dates',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_month,
                    size: 20,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      dateRangeText,
                      style: TextStyle(
                        color: _selectedDates.isEmpty
                            ? Colors.grey
                            : Colors.black87,
                        fontWeight: _selectedDates.isEmpty
                            ? FontWeight.normal
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.date_range),
                label: Text(
                  _durationDays == 1 ? 'Select Date' : 'Select Range',
                ),
                onPressed: _selectDates,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: BorderSide(color: AppColors.primary),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: (_selectedDates.length == _durationDays)
              ? () {
                  Navigator.pop(context, {
                    'durationDays': _durationDays,
                    'preferredDates': _selectedDates,
                  });
                }
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: const Text('Send Request'),
        ),
      ],
    );
  }
}
