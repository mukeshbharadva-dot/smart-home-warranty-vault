import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/app_settings.dart';
import '../models/appliance.dart';
import '../utils/formatters.dart';

class SpendingChartCard extends StatefulWidget {
  const SpendingChartCard({
    super.key,
    required this.spendingByCategory,
    required this.countByCategory,
    required this.settings,
  });

  final Map<ApplianceCategory, double> spendingByCategory;
  final Map<ApplianceCategory, int> countByCategory;
  final AppSettings settings;

  @override
  State<SpendingChartCard> createState() => _SpendingChartCardState();
}

class _SpendingChartCardState extends State<SpendingChartCard> {
  int _touchedIndex = -1;

  static const Map<ApplianceCategory, Color> _categoryColors = {
    ApplianceCategory.appliances: Color(0xFF0F766E),
    ApplianceCategory.mobilePc: Color(0xFF2563EB),
    ApplianceCategory.kitchen: Color(0xFFD97706),
    ApplianceCategory.vehicles: Color(0xFF7C3AED),
    ApplianceCategory.other: Color(0xFF64748B),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final entries =
        widget.spendingByCategory.entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    final total = entries.fold<double>(0, (s, e) => s + e.value);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.pie_chart_rounded, color: scheme.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Category Spending Breakdown',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (entries.isEmpty || total <= 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'Add appliances with purchase prices to see category analytics.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else ...[
              SizedBox(
                height: 200,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        pieTouchData: PieTouchData(
                          touchCallback: (event, response) {
                            setState(() {
                              if (!event.isInterestedForInteractions ||
                                  response == null ||
                                  response.touchedSection == null) {
                                _touchedIndex = -1;
                              } else {
                                _touchedIndex = response
                                    .touchedSection!
                                    .touchedSectionIndex;
                              }
                            });
                          },
                        ),
                        sectionsSpace: 2,
                        centerSpaceRadius: 56,
                        sections: List.generate(entries.length, (idx) {
                          final entry = entries[idx];
                          final pct = (entry.value / total) * 100;
                          final isTouched = idx == _touchedIndex;
                          return PieChartSectionData(
                            color: _categoryColors[entry.key] ?? scheme.primary,
                            value: entry.value,
                            radius: isTouched ? 42 : 34,
                            title: pct >= 8 ? '${pct.round()}%' : '',
                            titleStyle: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          );
                        }),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Total Vault',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppFormatters.formatCurrency(
                            total,
                            currencyCode: widget.settings.currencyCode,
                            currencySymbol: widget.settings.currencySymbol,
                            compact: true,
                          ),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ...entries.map((entry) {
                final color = _categoryColors[entry.key] ?? scheme.primary;
                final share = entry.value / total;
                final count = widget.countByCategory[entry.key] ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${entry.key.label} ($count)',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            AppFormatters.formatCurrency(
                              entry.value,
                              currencyCode: widget.settings.currencyCode,
                              currencySymbol: widget.settings.currencySymbol,
                            ),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: share,
                          minHeight: 6,
                          color: color,
                          backgroundColor: scheme.surfaceContainerHigh,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
