import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/app_theme.dart';

class DateStrip extends StatefulWidget {
  final DateTime selectedDate;
  final Function(DateTime) onDateSelected;

  const DateStrip({
    super.key,
    required this.selectedDate,
    required this.onDateSelected,
  });

  @override
  State<DateStrip> createState() => _DateStripState();
}

class _DateStripState extends State<DateStrip> {
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    // Index 6 adalah tanggal yang dipilih (tengah dari 13 hari)
    _pageController = PageController(initialPage: 6, viewportFraction: 0.18);
  }

  @override
  void didUpdateWidget(covariant DateStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedDate != widget.selectedDate) {
      _pageController.animateToPage(6, duration: const Duration(milliseconds: 500), curve: Curves.easeInOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dates = List.generate(
      13,
      (i) => widget.selectedDate.subtract(const Duration(days: 6)).add(Duration(days: i)),
    );

    return SizedBox(
      height: 100,
      child: PageView.builder(
        controller: _pageController,
        itemCount: dates.length,
        onPageChanged: (i) => widget.onDateSelected(dates[i]),
        itemBuilder: (context, index) {
          final date = dates[index];
          final isSelected = index == 6;

          return InkWell(
            onTap: () {
              _pageController.animateToPage(
                index,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
              );
              widget.onDateSelected(date);
            },
            borderRadius: BorderRadius.circular(12),
            child: AnimatedScale(
              scale: isSelected ? 1.2 : 0.9,
              duration: const Duration(milliseconds: 300),
              curve: Curves.fastOutSlowIn,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? BrandColors.greenDark : BrandColors.greenDark.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: isSelected
                      ? [BoxShadow(color: BrandColors.greenDark.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 4))]
                      : [],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${date.day}',
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.black,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      (date.day == DateTime.now().day && date.month == DateTime.now().month && date.year == DateTime.now().year)
                          ? 'TODAY'
                          : DateFormat('EEE', 'id_ID').format(date).toUpperCase(),
                      style: TextStyle(
                        color: isSelected ? Colors.white70 : Colors.black54,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
