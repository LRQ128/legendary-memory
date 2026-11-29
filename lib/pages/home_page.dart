import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/accounting_provider.dart';
import '../models/transaction.dart';
import '../services/sync_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _isSelecting = false;
  final Set<int> _selectedIds = {};
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (!_scrollController.hasClients) return;
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 300) {
        Provider.of<AccountingProvider>(context, listen: false)
            .loadMoreTransactions();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _toggleSelectMode() {
    setState(() {
      _isSelecting = !_isSelecting;
      if (!_isSelecting) _selectedIds.clear();
    });
  }

  void _toggleSelection(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _isSelecting = false;
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _selectAll() {
    final provider = Provider.of<AccountingProvider>(context, listen: false);
    final allIds = provider.transactions.map((tx) => tx.id!).toSet();
    setState(() {
      if (_selectedIds.length == allIds.length && allIds.isNotEmpty) {
        _selectedIds.clear();
      } else {
        _selectedIds.addAll(allIds);
      }
    });
  }

  Future<void> _deleteSelected() async {
    if (_selectedIds.isEmpty) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定删除选中的 ${_selectedIds.length} 条记录吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final provider = Provider.of<AccountingProvider>(context, listen: false);
    for (final id in _selectedIds) {
      await provider.deleteTransaction(id);
    }
    setState(() {
      _selectedIds.clear();
      _isSelecting = false;
    });
  }

  Future<void> _deleteSingle(BuildContext context, Transaction tx) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('删除「${tx.category} ${tx.type == 'income' ? '+' : '-'}${tx.amount.toStringAsFixed(2)}」？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('删除', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm == true) {
      await Provider.of<AccountingProvider>(context, listen: false).deleteTransaction(tx.id!);
    }
  }

  Widget _buildSyncIcon(int syncStatus) {
    if (syncStatus == 1) {
      return const Tooltip(
        message: '已同步到云端',
        child: Icon(Icons.cloud_done, size: 14, color: Color(0xFF4CAF50)),
      );
    } else {
      return const Tooltip(
        message: '未同步',
        child: Icon(Icons.cloud_off, size: 14, color: Colors.grey),
      );
    }
  }

  Widget _buildTrailing(Transaction tx, AccountingProvider provider) {
    final showPayer = provider.coupleMode && tx.payer.isNotEmpty;
    final isFirst = tx.payer == provider.payerNames.first;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showPayer) ...[
          Icon(isFirst ? Icons.person : Icons.favorite,
              size: 14, color: isFirst ? Colors.blue : Colors.pink),
          const SizedBox(width: 3),
        ],
        _buildSyncIcon(tx.syncStatus),
        const SizedBox(width: 4),
        Text(
          '${tx.type == 'income' ? '+' : '-'}${tx.amount.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: tx.type == 'income' ? const Color(0xFF4CAF50) : const Color(0xFFE53935),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AccountingProvider>(
      builder: (context, provider, _) {
        final allTxs = provider.transactions;
        final dateGroups = <String, List<Transaction>>{};
        for (final tx in allTxs) {
          final key = DateFormat('yyyy-MM-dd').format(tx.date);
          dateGroups.putIfAbsent(key, () => []);
          dateGroups[key]!.add(tx);
        }
        final sortedDates = dateGroups.keys.toList()..sort((a, b) => b.compareTo(a));
        final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

        return Scaffold(
          appBar: _isSelecting
              ? AppBar(
                  backgroundColor: const Color(0xFFE0F2F1),
                  leading: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: _toggleSelectMode,
                  ),
                  title: Text('已选 ${_selectedIds.length} 项'),
                  actions: [
                    TextButton(
                      onPressed: _selectAll,
                      child: Text('全选', style: TextStyle(color: _selectedIds.length < provider.transactions.length ? const Color(0xFF009688) : Colors.grey)),
                    ),
                    if (_selectedIds.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: _deleteSelected,
                      ),
                  ],
                )
              : null,
          body: allTxs.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  onRefresh: () => provider.refreshAll(),
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
                    children: [
                      _buildBookBar(provider),
                      _buildMonthSummary(provider),
                      _buildPayerFilter(provider),
                      const SizedBox(height: 8),
                      _buildAddButton(),
                      const SizedBox(height: 8),
                      for (final dateKey in sortedDates) ...[
                        _buildDateHeader(dateKey, dateGroups[dateKey]!, todayStr,
                            couple: provider.coupleMode,
                            dailyTotals: provider.dailyPayerTotals),
                        ...dateGroups[dateKey]!.map((tx) => _buildTransactionItem(context, provider, tx)),
                      ],
                      if (provider.hasMore)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Center(
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
        );
      },
    );
  }

  Widget _buildMiniRow(String label, double amount, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
          Text('¥${amount.toStringAsFixed(2)}',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }

  /// 情侣模式下的筛选栏：全部 / 瑞泉 / 京京
  Widget _buildPayerFilter(AccountingProvider provider) {
    if (!provider.coupleMode) return const SizedBox.shrink();
    final items = <String>['', ...provider.payerNames];
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: items.map((p) {
          final selected = provider.payerFilter == p;
          final label = p.isEmpty ? '全部' : p;
          final isFirst = p == provider.payerNames.first;
          final selColor = p.isEmpty
              ? Colors.grey.shade700
              : (isFirst ? Colors.blue : Colors.pink);
          final selBg = p.isEmpty
              ? Colors.grey.shade200
              : (isFirst ? const Color(0xFFE3F2FD) : const Color(0xFFFCE4EC));
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => provider.setPayerFilter(p),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: selected ? selBg : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: selected ? selColor : Colors.grey.shade300),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (p.isNotEmpty)
                      Icon(isFirst ? Icons.person : Icons.favorite,
                          size: 14, color: selColor),
                    if (p.isNotEmpty) const SizedBox(width: 4),
                    Text(label,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                selected ? FontWeight.w600 : FontWeight.normal,
                            color: selected
                                ? selColor
                                : Colors.grey.shade700)),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildBookBar(AccountingProvider provider) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: () => _showBookQuickSwitch(provider),
        child: Row(
          children: [
            const Icon(Icons.menu_book, size: 16, color: Color(0xFF009688)),
            const SizedBox(width: 4),
            Text(provider.currentBook?.name ?? '日常账本',
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF009688))),
            const Icon(Icons.arrow_drop_down, size: 16, color: Color(0xFF009688)),
          ],
        ),
      ),
    );
  }

  void _showBookQuickSwitch(AccountingProvider provider) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('切换账本',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            ...provider.books.map((b) => ListTile(
                  leading: Icon(Icons.menu_book,
                      color: b.id == provider.currentBookId
                          ? Colors.teal
                          : Colors.grey),
                  title: Text(b.name),
                  trailing: b.id == provider.currentBookId
                      ? const Icon(Icons.check, color: Colors.teal)
                      : null,
                  onTap: () async {
                    Navigator.pop(ctx);
                    await provider.switchBook(b.id!);
                  },
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthSummary(AccountingProvider provider) {
    if (provider.coupleMode) {
      return Row(
        children: List.generate(provider.payerNames.length, (i) {
          final name = provider.payerNames[i];
          final s = provider.payerSummary[name] ??
              const {'income': 0.0, 'expense': 0.0};
          final inc = s['income'] ?? 0.0;
          final exp = s['expense'] ?? 0.0;
          final isFirst = i == 0;
          final fg = isFirst ? Colors.blue : Colors.pink;
          return Expanded(
            child: Container(
              margin: EdgeInsets.only(right: i == 0 ? 8 : 0),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isFirst
                    ? const Color(0xFFE3F2FD)
                    : const Color(0xFFFCE4EC),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(isFirst ? Icons.person : Icons.favorite,
                          size: 14, color: fg),
                      const SizedBox(width: 4),
                      Text(name,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: fg)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _buildMiniRow('支出', exp, const Color(0xFFE53935)),
                  _buildMiniRow('收入', inc, const Color(0xFF43A047)),
                  _buildMiniRow('结余', inc - exp, fg),
                ],
              ),
            ),
          );
        }),
      );
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 2))],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildSummaryItem('本月支出', provider.monthExpense),
          _buildSummaryItem('本月收入', provider.monthIncome),
          _buildSummaryItem('结余', provider.monthIncome - provider.monthExpense),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(String label, double amount) {
    final isBalance = label == '结余';
    final Color numberColor = isBalance && amount < 0
        ? const Color(0xFFFF5252)
        : Colors.black;
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
        const SizedBox(height: 4),
        Text('¥${amount.toStringAsFixed(2)}',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: numberColor)),
      ],
    );
  }

  Widget _buildDateHeader(String dateKey, List<Transaction> txs, String todayStr,
      {bool couple = false,
      Map<String, Map<String, double>> dailyTotals = const {}}) {
    final provider = Provider.of<AccountingProvider>(context, listen: false);
    final daily = dailyTotals[dateKey];
    final date = DateTime.parse(dateKey);
    String label;
    if (dateKey == todayStr) {
      label = '今天';
    } else if (dateKey == DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 1)))) {
      label = '昨天';
    } else {
      label = '${date.month}月${date.day}日';
    }
    double total = 0;
    for (final tx in txs) {
      if (tx.type == 'expense') total += tx.amount; else total -= tx.amount;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4, left: 4, right: 4),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(width: 6),
          Text('${txs.length}笔', style: TextStyle(fontSize: 11, color: Colors.grey[500])),
          const Spacer(),
          if (couple && daily != null && daily.isNotEmpty)
            ...provider.payerNames.where((n) => daily.containsKey(n)).map((n) {
              final isFirst = n == provider.payerNames.first;
              final v = daily[n] ?? 0;
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(isFirst ? Icons.person : Icons.favorite,
                        size: 11, color: isFirst ? Colors.blue : Colors.pink),
                    const SizedBox(width: 2),
                    Text('¥${v.toStringAsFixed(2)}',
                        style: TextStyle(
                            fontSize: 11,
                            color: v >= 0
                                ? const Color(0xFF4CAF50)
                                : const Color(0xFFE53935))),
                  ],
                ),
              );
            })
          else
            Text(total >= 0 ? '支出 ¥${total.toStringAsFixed(2)}' : '结余 ¥${(-total).toStringAsFixed(2)}',
                style: TextStyle(fontSize: 11, color: total >= 0 ? const Color(0xFFE53935) : const Color(0xFF4CAF50))),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return SizedBox(
      height: 300,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.receipt_long_outlined, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 12),
            Text('你还没有任何记账', style: TextStyle(color: Colors.grey[500], fontSize: 15)),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionItem(BuildContext context, AccountingProvider provider, Transaction tx) {
    final icon = provider.getIconForCategory(tx.category);

    if (_isSelecting) {
      return Container(
        margin: const EdgeInsets.only(bottom: 1),
        decoration: BoxDecoration(
          color: _selectedIds.contains(tx.id) ? const Color(0xFFE0F2F1) : Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: ListTile(
          dense: true,
          leading: Checkbox(
            value: _selectedIds.contains(tx.id),
            activeColor: const Color(0xFF009688),
            onChanged: (_) => _toggleSelection(tx.id!),
          ),
          title: Row(
            children: [
              CircleAvatar(radius: 18, backgroundColor: Colors.grey[200], child: Icon(icon, color: Colors.black54, size: 18)),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tx.category, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                if (tx.note.isNotEmpty) Text(tx.note, style: TextStyle(fontSize: 11, color: Colors.grey[500])),
              ]),
            ],
          ),
          trailing: _buildTrailing(tx, provider),
          onTap: () => _toggleSelection(tx.id!),
        ),
      );
    }

    return Dismissible(
      key: ValueKey(tx.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 1),
        decoration: BoxDecoration(color: Colors.red[50], borderRadius: BorderRadius.circular(10)),
        child: const Icon(Icons.delete_outline, color: Colors.red),
      ),
      confirmDismiss: (_) async {
        await _deleteSingle(context, tx);
        return false;
      },
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => Navigator.pushNamed(context, '/edit', arguments: tx),
        onLongPress: () => setState(() { _isSelecting = true; _selectedIds.add(tx.id!); }),
        child: Container(
          margin: const EdgeInsets.only(bottom: 1),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
          child: ListTile(
            dense: true,
            leading: CircleAvatar(radius: 18, backgroundColor: Colors.grey[200], child: Icon(icon, color: Colors.black54, size: 18)),
            title: Row(children: [
              Text(tx.category, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              if (tx.note.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 6), child: Text(tx.note, style: TextStyle(fontSize: 11, color: Colors.grey[500]))),
            ]),
            trailing: _buildTrailing(tx, provider),
          ),
        ),
      ),
    );
  }

  /// 添加一笔新记账按钮
  Widget _buildAddButton() {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton.icon(
        onPressed: () => Navigator.pushNamed(context, '/add'),
        icon: const Icon(Icons.add_circle_outline, size: 20),
        label: const Text('添加一笔新记账', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF009688),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 0,
        ),
      ),
    );
  }
}
