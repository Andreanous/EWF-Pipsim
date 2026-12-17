import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/app_theme.dart';

class CalendarPopup extends StatefulWidget {
  final DateTime? initialStartDate;
  final DateTime? initialEndDate;
  final Function(DateTime, DateTime)? onApplyClick;

  const CalendarPopup({
    Key? key,
    this.initialStartDate,
    this.initialEndDate,
    this.onApplyClick,
  }) : super(key: key);

  @override
  _CalendarPopupState createState() => _CalendarPopupState();
}

class _CalendarPopupState extends State<CalendarPopup> {
  List<DateTime> dateList = <DateTime>[];
  DateTime currentMonthDate = DateTime.now();
  DateTime? startDate;
  DateTime? endDate;

  @override
  void initState() {
    setListOfDate(currentMonthDate);
    startDate = widget.initialStartDate;
    endDate = widget.initialEndDate;
    super.initState();
  }

  void setListOfDate(DateTime monthDate) {
    dateList.clear();
    final DateTime newDate = DateTime(monthDate.year, monthDate.month, 0);
    int previousMothDay = newDate.weekday;
    if (previousMothDay < 7) {
      for (int i = 1; i <= previousMothDay; i++) {
        dateList.add(newDate.subtract(Duration(days: previousMothDay - i)));
      }
    }
    for (int i = 0; i < (42 - previousMothDay); i++) {
      dateList.add(newDate.add(Duration(days: i + 1)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              IconButton(
                onPressed: () => setState(() {
                  currentMonthDate = DateTime(currentMonthDate.year, currentMonthDate.month - 1);
                  setListOfDate(currentMonthDate);
                }),
                icon: const Icon(Icons.chevron_left),
              ),
              Text(
                DateFormat('MMMM, yyyy').format(currentMonthDate),
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
              ),
              IconButton(
                onPressed: () => setState(() {
                  currentMonthDate = DateTime(currentMonthDate.year, currentMonthDate.month + 1);
                  setListOfDate(currentMonthDate);
                }),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          GridView.builder(
            shrinkWrap: true,
            itemCount: dateList.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7),
            itemBuilder: (context, index) {
              final date = dateList[index];
              final isSelected = (startDate != null && isSameDay(startDate!, date)) ||
                                 (endDate != null && isSameDay(endDate!, date));
              final isToday = isSameDay(DateTime.now(), date);
              
              return InkWell(
                onTap: () => onDateClick(date),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isSelected ? BrandColors.greenDark : Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${date.day}',
                      style: TextStyle(
                        color: isSelected ? Colors.white : (date.month == currentMonthDate.month ? Colors.black : Colors.grey),
                        fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              if (startDate != null) {
                // Gunakan endDate jika ada, jika tidak gunakan startDate sebagai default
                widget.onApplyClick!(startDate!, endDate ?? startDate!);
                Navigator.pop(context);
              }
            },
            child: const Text('Terapkan'),
          ),
        ],
      ),
    );
  }

  bool isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  void onDateClick(DateTime date) {
    setState(() {
      startDate = date;
      endDate = date;
    });
  }
}
