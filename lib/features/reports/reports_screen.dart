import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/colors.dart';
import '../../core/money.dart';
import '../auth/auth_repository.dart';
import '../expense/category_repository.dart';
import '../expense/expense_repository.dart';
import '../family/member_names.dart';
import '../summary/month_picker.dart';
import '../summary/month_balance.dart';
import 'report_data.dart';

const _palette = [
  Color(0xFF4CAF50),
  Color(0xFF2196F3),
  Color(0xFFFF9800),
  Color(0xFF9C27B0),
  Color(0xFFE91E63),
  Color(0xFF009688),
  Color(0xFF795548),
  Color(0xFF3F51B5),
];
const _uncategorized = Color(0xFF9E9E9E);

/// Monthly spending reports. Every figure comes from the database; the charts
/// only draw them. Each chart has a text list beside it, so nothing depends on
/// seeing the chart.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({
    super.key,
    required this.familyId,
    required this.currency,
  });

  final String familyId;
  final String currency;

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  DateTime _month = firstOfMonth(DateTime.now());
  int _trendMonths = 6;

  String get _familyId => widget.familyId;
  String get _currency => widget.currency;
  ReportKey get _key => (familyId: _familyId, month: _month);

  void _reloadAll() {
    ref.invalidate(monthBalanceProvider);
    ref.invalidate(categoryTotalsProvider);
    ref.invalidate(memberTotalsProvider);
    ref.invalidate(dailyTotalsProvider);
    ref.invalidate(monthlyTrendProvider);
  }

  /// Opens History limited to [month] (and to [categoryId] when given).
  void _openHistory(DateTime month, {String? categoryId}) {
    String d(DateTime x) => x.toIso8601String().substring(0, 10);
    final uri = Uri(
      path: '/transactions',
      queryParameters: {
        'category': ?categoryId,
        'from': d(DateTime(month.year, month.month, 1)),
        'to': d(DateTime(month.year, month.month + 1, 0)),
      },
    );
    context.go(uri.toString());
  }

  @override
  Widget build(BuildContext context) {
    // The live feed tells us when expenses change; the reports are not live.
    ref.listen(expensesProvider(_familyId), (_, _) => _reloadAll());

    final monthName = DateFormat.MMMM().format(_month);
    final categories = ref.watch(categoryTotalsProvider(_key));

    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: RefreshIndicator(
        onRefresh: () async => _reloadAll(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            MonthPicker(
              month: _month,
              onChanged: (m) => setState(() => _month = m),
            ),
            _totalCard(monthName),
            _Section(
              title: 'By category',
              child: categories.when(
                loading: _loading,
                error: (_, _) => _retry(
                  'Could not load categories.',
                  () => ref.invalidate(categoryTotalsProvider),
                ),
                data: (list) => list.isEmpty
                    ? _empty('No expenses in $monthName.')
                    : _categoryChart(list),
              ),
            ),
            _Section(
              title: 'By person',
              child: ref
                  .watch(memberTotalsProvider(_key))
                  .when(
                    loading: _loading,
                    error: (_, _) => _retry(
                      'Could not load members.',
                      () => ref.invalidate(memberTotalsProvider),
                    ),
                    data: (list) => list.isEmpty
                        ? _empty('No expenses in $monthName.')
                        : _memberChart(list),
                  ),
            ),
            _Section(
              title: 'Month by month',
              trailing: SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 6, label: Text('6 months')),
                  ButtonSegment(value: 12, label: Text('12 months')),
                ],
                selected: {_trendMonths},
                onSelectionChanged: (s) =>
                    setState(() => _trendMonths = s.first),
              ),
              child: ref
                  .watch(
                    monthlyTrendProvider((
                      familyId: _familyId,
                      endMonth: _month,
                      months: _trendMonths,
                    )),
                  )
                  .when(
                    loading: _loading,
                    error: (_, _) => _retry(
                      'Could not load the trend.',
                      () => ref.invalidate(monthlyTrendProvider),
                    ),
                    data: _trendChart,
                  ),
            ),
            _Section(
              title: 'Day by day in $monthName',
              child: categories.value?.isEmpty ?? false
                  ? _empty('No expenses in $monthName.')
                  : ref
                        .watch(dailyTotalsProvider(_key))
                        .when(
                          loading: _loading,
                          error: (_, _) => _retry(
                            'Could not load daily spending.',
                            () => ref.invalidate(dailyTotalsProvider),
                          ),
                          data: _dailyChart,
                        ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- pieces ----

  Widget _totalCard(String monthName) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ref
              .watch(monthBalanceProvider(_key))
              .when(
                loading: () => const SizedBox(
                  height: 48,
                  child: Center(child: LinearProgressIndicator()),
                ),
                error: (_, _) => _retry(
                  'Could not load the total.',
                  () => ref.invalidate(monthBalanceProvider),
                ),
                data: (b) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Spent in $monthName',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$_currency ${formatAmount(b.spent)}',
                      style: const TextStyle(
                        fontFeatures: tabularFigures,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${b.expenseCount} ${b.expenseCount == 1 ? 'expense' : 'expenses'}',
                    ),
                    const Divider(height: 24),
                    _moneyRow('Income', '$_currency ${formatAmount(b.income)}'),
                    _moneyRow(
                      b.saved ? 'Savings' : 'Overspent',
                      '$_currency ${formatAmount(b.balance)}',
                      color: b.saved
                          ? const Color(0xFF2E7D32)
                          : const Color(0xFFD32F2F),
                    ),
                  ],
                ),
              ),
        ),
      ),
    );
  }

  Widget _categoryChart(List<CategoryTotal> list) {
    final byId = {
      for (final c
          in ref.watch(categoriesProvider(_familyId)).value ??
              const <Category>[])
        c.id: c,
    };
    Color colorOf(int i) {
      final t = list[i];
      if (t.categoryId == null) return _uncategorized;
      return colorFromHex(byId[t.categoryId]?.color) ??
          _palette[i % _palette.length];
    }

    return Column(
      children: [
        Semantics(
          label:
              'Pie chart of spending by category. The list below has the figures.',
          child: ExcludeSemantics(
            child: SizedBox(
              height: 220,
              child: PieChart(
                PieChartData(
                  centerSpaceRadius: 36,
                  sectionsSpace: 2,
                  sections: [
                    for (var i = 0; i < list.length; i++)
                      PieChartSectionData(
                        value: list[i].total.toDouble(),
                        color: colorOf(i),
                        radius: 70,
                        title: list[i].share >= 8
                            ? '${_percent(list[i].share)}%'
                            : '',
                        titleStyle: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                  pieTouchData: PieTouchData(
                    touchCallback: (event, response) {
                      if (event is! FlTapUpEvent) return;
                      final i = response?.touchedSection?.touchedSectionIndex;
                      if (i != null && i >= 0 && i < list.length) {
                        _openHistory(_month, categoryId: list[i].categoryId);
                      }
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        for (var i = 0; i < list.length; i++)
          ListTile(
            dense: true,
            leading: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: colorOf(i),
                shape: BoxShape.circle,
              ),
            ),
            title: Text(list[i].name ?? 'Uncategorized'),
            subtitle: Text('${_percent(list[i].share)}%'),
            trailing: Text(
              '$_currency ${formatAmount(list[i].total)}',
              style: const TextStyle(
                fontFeatures: tabularFigures,
                fontWeight: FontWeight.w600,
              ),
            ),
            onTap: () => _openHistory(_month, categoryId: list[i].categoryId),
          ),
      ],
    );
  }

  Widget _memberChart(List<MemberTotal> list) {
    final names =
        ref.watch(memberNamesProvider).value ?? const <String, String>{};
    final me = ref.watch(currentUserIdProvider);
    String nameOf(MemberTotal m) =>
        m.userId == me ? 'You' : (names[m.userId] ?? 'Member');

    return Column(
      children: [
        Semantics(
          label:
              'Bar chart of spending by person. The list below has the figures.',
          child: ExcludeSemantics(
            child: SizedBox(
              height: 180,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: _titles(
                    (i) => nameOf(list[i]).length > 9
                        ? '${nameOf(list[i]).substring(0, 8)}…'
                        : nameOf(list[i]),
                    list.length,
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, i, rod, _) => BarTooltipItem(
                        '${nameOf(list[i])}\n$_currency ${formatAmount(list[i].total)}',
                        const TextStyle(
                          fontFeatures: tabularFigures,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < list.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: list[i].total.toDouble(),
                            color: _palette[i % _palette.length],
                            width: 28,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        for (final m in list)
          ListTile(
            dense: true,
            title: Text(nameOf(m)),
            subtitle: Text('${_percent(m.share)}%'),
            trailing: Text(
              '$_currency ${formatAmount(m.total)}',
              style: const TextStyle(
                fontFeatures: tabularFigures,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _trendChart(List<MonthPoint> points) {
    final label = DateFormat.MMM();
    return Semantics(
      label:
          'Bar chart of spending for the last $_trendMonths months. Tap a bar to see that month in History.',
      child: ExcludeSemantics(
        child: SizedBox(
          height: 200,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: _titles(
                (i) => label.format(points[i].month),
                points.length,
                fontSize: 10,
              ),
              barTouchData: BarTouchData(
                touchCallback: (event, response) {
                  if (event is! FlTapUpEvent) return;
                  final i = response?.spot?.touchedBarGroupIndex;
                  if (i != null && i >= 0 && i < points.length) {
                    _openHistory(points[i].month);
                  }
                },
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, i, rod, _) => BarTooltipItem(
                    '${DateFormat.yMMM().format(points[i].month)}\n$_currency ${formatAmount(points[i].total)}',
                    const TextStyle(
                      fontFeatures: tabularFigures,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < points.length; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: points[i].total.toDouble(),
                        color: points[i].month == _month
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: 0.35),
                        width: _trendMonths == 6 ? 22 : 12,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dailyChart(List<DayPoint> points) {
    final monthAbbrev = DateFormat.MMM().format(_month);
    return Semantics(
      label:
          'Line chart of daily spending in ${DateFormat.MMMM().format(_month)}.',
      child: ExcludeSemantics(
        child: SizedBox(
          height: 200,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 24, 0),
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 5,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text(
                          '${value.toInt()}',
                          style: const TextStyle(fontSize: 10),
                        ),
                      ),
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (spots) => [
                      for (final s in spots)
                        LineTooltipItem(
                          '${s.x.toInt()} $monthAbbrev\n$_currency ${formatAmount(s.y)}',
                          const TextStyle(
                            fontFeatures: tabularFigures,
                            color: Colors.white,
                          ),
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (var i = 0; i < points.length; i++)
                        FlSpot((i + 1).toDouble(), points[i].total.toDouble()),
                    ],
                    color: Theme.of(context).colorScheme.primary,
                    barWidth: 2,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: Theme.of(
                        context,
                      ).colorScheme.primary.withValues(alpha: 0.15),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  FlTitlesData _titles(
    String Function(int) label,
    int count, {
    double fontSize = 11,
  }) {
    return FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 28,
          getTitlesWidget: (value, meta) {
            final i = value.toInt();
            if (i < 0 || i >= count) return const SizedBox.shrink();
            return SideTitleWidget(
              meta: meta,
              child: Text(label(i), style: TextStyle(fontSize: fontSize)),
            );
          },
        ),
      ),
    );
  }

  Widget _moneyRow(String label, String value, {Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontFeatures: tabularFigures,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    ),
  );

  // ---- small helpers ----

  static String _percent(num share) => NumberFormat('0.#').format(share);

  Widget _loading() => const SizedBox(
    height: 120,
    child: Center(child: CircularProgressIndicator()),
  );

  Widget _empty(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Center(child: Text(text)),
  );

  Widget _retry(String message, VoidCallback onRetry) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          if (trailing != null) ...[const SizedBox(height: 8), trailing!],
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
