import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/dates.dart';
import '../auth/auth_repository.dart';
import '../expense/category_repository.dart';
import '../expense/expense.dart';
import '../expense/expense_actions.dart';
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

  HistoryQuery get _query {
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
      limit: _limit,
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
                      for (final c in categories)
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
    final query = _query;
    final result = ref.watch(historyProvider(query));
    ref.watch(
      categoriesProvider(widget.familyId),
    ); // keep it loaded for the picker

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        backgroundColor: Colors.orangeAccent,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search notes and categories',
                prefixIcon: const Icon(Icons.search),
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
                border: const OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(40)),
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                ActionChip(
                  avatar: const Icon(Icons.category, size: 18),
                  label: Text(
                    _categoryIds.isEmpty
                        ? 'Category'
                        : 'Category (${_categoryIds.length})',
                  ),
                  onPressed: _pickCategories,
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
                    child: Chip(
                      avatar: const Icon(Icons.date_range, size: 18),
                      label: Text(_dateLabel),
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
                    child: Chip(
                      avatar: const Icon(Icons.sort, size: 18),
                      label: Text(_sort.label),
                    ),
                  ),
                ),
                if (query.hasFilters || _searchController.text.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: _clearFilters,
                    child: const Text('Clear filters'),
                  ),
                ],
              ],
            ),
          ),
          Expanded(child: _results(context, result, query)),
        ],
      ),
    );
  }

  Widget _results(
    BuildContext context,
    AsyncValue<List<Expense>> result,
    HistoryQuery query,
  ) {
    return result.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Could not load expenses.'),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => ref.invalidate(historyProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (all) {
        final rows = all.where((e) => !hidden.contains(e.id)).toList();
        if (rows.isEmpty) {
          return Center(
            child: query.hasFilters
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('No transactions match your filters.'),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _clearFilters,
                        child: const Text('Clear filters'),
                      ),
                    ],
                  )
                : const Text('No transactions yet.'),
          );
        }
        final names = ref.watch(memberNamesProvider).value ?? const {};
        final categories = {
          for (final c
              in ref.watch(categoriesProvider(widget.familyId)).value ??
                  const <Category>[])
            c.id: c.name,
        };
        final me = ref.watch(currentUserIdProvider);
        // Day headers only make sense when the list is in date order.
        final byDay = !query.sort.byAmount;
        final items = byDay ? groupByDay(rows) : [...rows];
        final hasMore = all.length >= query.limit;

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(historyProvider),
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: items.length + (hasMore ? 1 : 0),
            itemBuilder: (context, i) {
              if (i == items.length) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: OutlinedButton(
                    onPressed: () =>
                        setState(() => _limit += HistoryQuery.pageSize),
                    child: const Text('Load more'),
                  ),
                );
              }
              final item = items[i];
              if (item is DateTime) return DayHeader(item);
              final e = item as Expense;
              return expenseTile(
                context,
                expense: e,
                category: e.categoryId == null
                    ? null
                    : categories[e.categoryId],
                payer: e.userId == me ? 'You' : (names[e.userId] ?? 'Member'),
                currency: widget.currency,
                mine: e.userId == me,
              );
            },
          ),
        );
      },
    );
  }
}
