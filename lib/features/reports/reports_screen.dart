import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../core/colors.dart';
import '../../core/money.dart';
import '../auth/auth_repository.dart';
import '../expense/category_repository.dart';
import '../expense/expense_repository.dart';
import '../family/member_names.dart';
import '../summary/month_picker.dart';
import '../summary/month_balance.dart';
import 'report_data.dart';

// Fallback colours (the Stitch category colours) for categories that have none.
const _palette = [
  Color(0xFF1565C0),
  Color(0xFF00695C),
  Color(0xFF2E7D32),
  Color(0xFF6A1B9A),
  Color(0xFFF57F17),
  Color(0xFFAD1457),
  Color(0xFFC62828),
  Color(0xFF546E7A),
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
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => _reloadAll(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              Text(
                'Reports',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 16),
              MonthPicker(
                month: _month,
                onChanged: (m) => setState(() => _month = m),
              ),
              const SizedBox(height: 16),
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
                trailing: _RangeToggle(
                  value: _trendMonths,
                  onChanged: (v) => setState(() => _trendMonths = v),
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
      ),
    );
  }

  // ---- pieces ----

  Widget _totalCard(String monthName) {
    final money = context.money;
    final text = Theme.of(context).textTheme;
    return Card(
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
              data: (b) {
                final n = b.expenseCount;
                final big = text.headlineMedium?.copyWith(
                  fontSize: 22,
                  fontFeatures: tabularFigures,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Spent in $monthName',
                                style: text.bodySmall,
                              ),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '$_currency ${formatAmount(b.spent)}',
                                  style: big,
                                ),
                              ),
                              Text(
                                '$n ${n == 1 ? 'expense' : 'expenses'}',
                                style: text.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Income', style: text.bodySmall),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '+$_currency ${formatAmount(b.income)}',
                                  style: big?.copyWith(color: money.saved),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            b.saved
                                ? 'Saved this month'
                                : 'Overspent this month',
                            style: text.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              '${b.saved ? '+' : ''}$_currency '
                              '${formatAmount(b.balance)}',
                              style: text.titleMedium?.copyWith(
                                color: b.saved ? money.saved : money.over,
                                fontFeatures: tabularFigures,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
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

    final text = Theme.of(context).textTheme;
    final onSurface = Theme.of(context).colorScheme.onSurface;

    Widget donut(double size) => Semantics(
      label:
          'Donut chart of spending by category. The list beside it has the figures.',
      child: ExcludeSemantics(
        child: SizedBox(
          width: size,
          height: size,
          child: PieChart(
            PieChartData(
              centerSpaceRadius: size * 0.3,
              sectionsSpace: 2,
              sections: [
                for (var i = 0; i < list.length; i++)
                  PieChartSectionData(
                    value: list[i].total.toDouble(),
                    color: colorOf(i),
                    radius: size * 0.2,
                    showTitle: false,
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
    );

    Widget legend() => Column(
      children: [
        for (var i = 0; i < list.length; i++)
          InkWell(
            onTap: () => _openHistory(_month, categoryId: list[i].categoryId),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 32),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: colorOf(i),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      list[i].name ?? 'Uncategorized',
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: onSurface),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 2,
                    child: Text(
                      '$_currency ${formatAmount(list[i].total)} '
                      '(${_percent(list[i].share)}%)',
                      textAlign: TextAlign.end,
                      style: text.bodySmall?.copyWith(
                        fontFeatures: tabularFigures,
                        color: onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );

    // As in the design: donut on the left, legend on the right. On a narrow
    // screen or with large text the legend would be cramped, so it goes below.
    return LayoutBuilder(
      builder: (context, c) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        if (c.maxWidth >= 300 * scale) {
          return Row(
            children: [
              donut(112),
              const SizedBox(width: 16),
              Expanded(child: legend()),
            ],
          );
        }
        return Column(
          children: [donut(160), const SizedBox(height: 8), legend()],
        );
      },
    );
  }

  Widget _memberChart(List<MemberTotal> list) {
    final names =
        ref.watch(memberNamesProvider).value ?? const <String, String>{};
    final me = ref.watch(currentUserIdProvider);
    String nameOf(MemberTotal m) =>
        m.userId == me ? 'You' : (names[m.userId] ?? 'Member');

    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (var i = 0; i < list.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  nameOf(list[i]),
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(color: scheme.onSurface),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '$_currency ${formatAmount(list[i].total)} · '
                  '${_percent(list[i].share)}%',
                  textAlign: TextAlign.end,
                  style: text.bodySmall?.copyWith(
                    fontFeatures: tabularFigures,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Semantics(
            label: '${nameOf(list[i])} ${_percent(list[i].share)} percent',
            child: ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  // The share is worked out in SQL; this only draws it.
                  value: (list[i].share.toDouble() / 100).clamp(0.0, 1.0),
                  minHeight: 12,
                  color: _palette[(i + 2) % _palette.length],
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
            ),
          ),
        ],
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
                            : Theme.of(context).colorScheme.primaryContainer,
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
                    barWidth: 3,
                    isCurved: false,
                    dotData: const FlDotData(show: false),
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
      padding: const EdgeInsets.only(top: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(
                        context,
                      ).textTheme.titleMedium?.copyWith(fontSize: 16),
                    ),
                  ),
                  ?trailing,
                ],
              ),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// The 6M / 12M switch above the month-by-month chart.
class _RangeToggle extends StatelessWidget {
  const _RangeToggle({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget option(int months, String label) {
      final on = value == months;
      return Semantics(
        button: true,
        selected: on,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => onChanged(months),
          child: Container(
            constraints: const BoxConstraints(minHeight: 32, minWidth: 40),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: on ? scheme.surfaceContainerLowest : null,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: on ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [option(6, '6M'), option(12, '12M')],
      ),
    );
  }
}
