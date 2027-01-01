import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/colors.dart';
import '../../core/dates.dart';
import '../auth/auth_repository.dart';
import '../expense/category_repository.dart';
import '../expense/expense.dart';
import '../expense/expense_actions.dart';
import '../expense/expense_repository.dart';
import '../family/member_names.dart';
import 'history_query.dart';

/// Every expense of the family, with search, category and date filters, and
/// sorting. Reads from the database (no 200-row cap) and loads 50 at a time.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({
    super.key,
    required this.familyId,
    required this.currency,
    this.initialCategoryIds = const {},
    this.initialRange,
  });

  final String familyId;
  final String currency;

  /// Filters to start with, for example when opened from a report chart.
  final Set<String> initialCategoryIds;
  final DateTimeRange? initialRange;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen>
    with ExpenseActions<HistoryScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  String _term = '';
  Set<String> _categoryIds = {};
  DatePreset _preset = DatePreset.all;
  DateTimeRange? _custom;
  HistorySort _sort = HistorySort.newest;
  int _limit = HistoryQuery.pageSize;

  @override
  void initState() {
    super.initState();
    _categoryIds = {...widget.initialCategoryIds};
    if (widget.initialRange != null) {
      _custom = widget.initialRange;
      _preset = DatePreset.custom;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  HistoryQuery _queryFor(int limit) {
    DateTime? from;
    DateTime? to;
    if (_preset == DatePreset.custom && _custom != null) {
      from = _custom!.start;
      to = _custom!.end;
    } else if (presetRange(_preset, DateTime.now()) case final r?) {
      from = r.from;
      to = r.to;
    }
    return HistoryQuery(
      familyId: widget.familyId,
      search: _term,
      categoryIds: _categoryIds.toList()..sort(),
      from: from,
      to: to,
      sort: _sort,
      limit: limit,
    );
  }

  @override
  void expensesChanged() => ref.invalidate(historyProvider);

  void _onSearchChanged(String text) {
    setState(() {}); // shows or hides the clear button
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _term = text.trim();
        _limit = HistoryQuery.pageSize;
      });
    });
  }

  void _clearFilters() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() {
      _term = '';
      _categoryIds = {};
      _preset = DatePreset.all;
      _custom = null;
      _limit = HistoryQuery.pageSize;
    });
  }

  Future<void> _pickCategories() async {
    // Wait for the list: it may not be loaded yet, for example when the
    // history is empty and nothing else has asked for the categories.
    final List<Category> categories;
    try {
      categories = await ref.read(categoriesProvider(widget.familyId).future);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load categories. Try again.')),
      );
      return;
    }
    if (!mounted) return;
    final picked = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        final selected = {..._categoryIds};
        return StatefulBuilder(
          builder: (ctx, setSheet) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Filter by category',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final c in [
                        ...categories,
                        const Category(
                          id: uncategorizedId,
                          name: 'Uncategorized',
                        ),
                      ])
                        CheckboxListTile(
                          value: selected.contains(c.id),
                          title: Text(c.name),
                          onChanged: (on) => setSheet(
                            () => on == true
                                ? selected.add(c.id)
                                : selected.remove(c.id),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: () => setSheet(selected.clear),
                        child: const Text('Clear'),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, selected),
                        child: const Text('Apply'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (picked != null) {
      setState(() {
        _categoryIds = picked;
        _limit = HistoryQuery.pageSize;
      });
    }
  }

  Future<void> _setPreset(DatePreset preset) async {
    if (preset == DatePreset.custom) {
      final now = DateTime.now();
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: DateTime(now.year + 1),
        initialDateRange: _custom,
      );
      if (range == null) return;
      setState(() {
        _custom = range;
        _preset = DatePreset.custom;
        _limit = HistoryQuery.pageSize;
      });
      return;
    }
    setState(() {
      _preset = preset;
      _limit = HistoryQuery.pageSize;
    });
  }

  String get _dateLabel {
    switch (_preset) {
      case DatePreset.all:
        return 'Any date';
      case DatePreset.thisWeek:
        return 'This week';
      case DatePreset.thisMonth:
        return 'This month';
      case DatePreset.lastMonth:
        return 'Last month';
      case DatePreset.thisYear:
        return 'This year';
      case DatePreset.custom:
        final f = DateFormat('d MMM');
        return _custom == null
            ? 'Custom'
            : '${f.format(_custom!.start)} – ${f.format(_custom!.end)}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _queryFor(_limit);
    var result = ref.watch(historyProvider(query));
    // A new limit is a new query; without this the list blanks and jumps to
    // the top on "Load more".
    if (_limit > HistoryQuery.pageSize &&
        !result.hasValue &&
        !result.hasError) {
      result = ref.watch(
        historyProvider(_queryFor(_limit - HistoryQuery.pageSize)),
      );
    }
    ref.watch(
      categoriesProvider(widget.familyId),
    ); // keep it loaded for the picker
    final scheme = Theme.of(context).colorScheme;
    final filtered = query.hasFilters || _searchController.text.isNotEmpty;

    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c, width: w),
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'History',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  if (filtered)
                    TextButton(
                      onPressed: _clearFilters,
                      child: const Text('Clear filters'),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search notes and categories',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: scheme.surfaceContainerLowest,
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _searchController.clear();
                            _onSearchChanged('');
                          },
                        ),
                  border: border(scheme.outlineVariant),
                  enabledBorder: border(scheme.outlineVariant),
                  focusedBorder: border(scheme.primary, 2),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  _FilterChip(
                    icon: Icons.category_outlined,
                    label: _categoryIds.isEmpty
                        ? 'Category'
                        : 'Category (${_categoryIds.length})',
                    active: _categoryIds.isNotEmpty,
                    onTap: _pickCategories,
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<DatePreset>(
                    onSelected: _setPreset,
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: DatePreset.all,
                        child: Text('Any date'),
                      ),
                      PopupMenuItem(
                        value: DatePreset.thisWeek,
                        child: Text('This week'),
                      ),
                      PopupMenuItem(
                        value: DatePreset.thisMonth,
                        child: Text('This month'),
                      ),
                      PopupMenuItem(
                        value: DatePreset.lastMonth,
                        child: Text('Last month'),
                      ),
                      PopupMenuItem(
                        value: DatePreset.thisYear,
                        child: Text('This year'),
                      ),
                      PopupMenuItem(
                        value: DatePreset.custom,
                        child: Text('Custom range…'),
                      ),
                    ],
                    child: IgnorePointer(
                      child: _FilterChip(
                        icon: Icons.calendar_today_outlined,
                        label: _dateLabel,
                        active: _preset != DatePreset.all,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<HistorySort>(
                    onSelected: (s) => setState(() {
                      _sort = s;
                      _limit = HistoryQuery.pageSize;
                    }),
                    itemBuilder: (_) => [
                      for (final s in HistorySort.values)
                        PopupMenuItem(value: s, child: Text(s.label)),
                    ],
                    child: IgnorePointer(
                      child: _FilterChip(
                        icon: Icons.sort,
                        label: _sort.label,
                        active: false,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _results(context, result, query)),
          ],
        ),
      ),
    );
  }

  Widget _results(
    BuildContext context,
    AsyncValue<List<Expense>> result,
    HistoryQuery query,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context).textTheme;

    return result.when(
      loading: () => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              height: 80,
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
        ],
      ),
      error: (_, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Align(
          alignment: Alignment.topCenter,
          child: Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: scheme.error),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_off, size: 32, color: scheme.error),
                  const SizedBox(height: 12),
                  Text('Could not load expenses.', style: theme.titleMedium),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => ref.invalidate(historyProvider),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      data: (all) {
        final rows = all.where((e) => !hidden.contains(e.id)).toList();
        if (rows.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: Alignment.topCenter,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        query.hasFilters
                            ? Icons.search_off
                            : Icons.receipt_long,
                        size: 48,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        query.hasFilters
                            ? 'No transactions match your filters.'
                            : 'No transactions yet.',
                        textAlign: TextAlign.center,
                        style: theme.titleMedium,
                      ),
                      if (query.hasFilters) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Try clearing your category or date filters to see '
                          'all family entries.',
                          textAlign: TextAlign.center,
                          style: theme.bodySmall,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.tonal(
                          onPressed: _clearFilters,
                          child: const Text('Clear filters'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        final names = ref.watch(memberNamesProvider).value ?? const {};
        final cats =
            ref.watch(categoriesProvider(widget.familyId)).value ??
            const <Category>[];
        final categories = {for (final c in cats) c.id: c.name};
        final colors = {for (final c in cats) c.id: colorFromHex(c.color)};
        final me = ref.watch(currentUserIdProvider);
        final hasMore = all.length >= query.limit;

        Widget tile(Expense e) => expenseTile(
          context,
          expense: e,
          category: e.categoryId == null ? null : categories[e.categoryId],
          payer: e.userId == me ? 'You' : (names[e.userId] ?? 'Member'),
          currency: widget.currency,
          mine: e.userId == me,
          paidBy: true,
          categoryColor: e.categoryId == null ? null : colors[e.categoryId],
        );

        Widget card(List<Expense> list) => Card(
          child: Column(
            children: [
              for (var i = 0; i < list.length; i++) ...[
                if (i > 0) const Divider(),
                tile(list[i]),
              ],
            ],
          ),
        );

        // Day cards only make sense when the list is in date order.
        final sections = <Widget>[];
        if (query.sort.byAmount) {
          sections.add(card(rows));
        } else {
          for (final item in groupByDay(rows)) {
            if (item is DateTime) {
              sections.add(
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
                  child: Text(
                    formatDayHeader(item),
                    style: theme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
              sections.add(
                card([
                  for (final e in rows)
                    if (e.spentOn == item) e,
                ]),
              );
            }
          }
        }

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(historyProvider),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              ...sections,
              if (hasMore) ...[
                const SizedBox(height: 16),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: scheme.surfaceContainerLowest,
                    side: BorderSide(color: scheme.outlineVariant),
                  ),
                  onPressed: () =>
                      setState(() => _limit += HistoryQuery.pageSize),
                  child: const Text('Load more'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// A rounded filter button. Green-tinted with a green border while its filter
/// is applied.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.icon,
    required this.label,
    required this.active,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = active ? scheme.onPrimaryContainer : scheme.onSurface;
    return Material(
      color: active ? scheme.primaryContainer : scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: active ? scheme.primary : scheme.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
