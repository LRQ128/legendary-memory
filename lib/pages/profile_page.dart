import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/accounting_provider.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';
import '../services/couple_service.dart';
import '../theme/app_theme.dart';
import 'import_export_page.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AccountingProvider>(context);
    final count = provider.totalTransactionCount;
    final auth = context.watch<AuthService>();
    final sync = context.watch<SyncService>();
    final couple = context.watch<CoupleService>();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // User info header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: AppTheme.primaryGreen,
                  child: const Text('L&W',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 8),
                Text(
                  auth.email ?? '未登录',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  provider.coupleMode
                      ? '${provider.payerNames.last} 共同记账中'
                      : '已记录 $count 条账单',
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 12),
                Row(
                  children: List.generate(provider.payerNames.length, (i) {
                    final name = provider.payerNames[i];
                    final isFirst = i == 0;
                    final cnt = provider.payerCounts[name] ?? 0;
                    return Expanded(
                      child: Container(
                        margin: EdgeInsets.only(right: i == 0 ? 8 : 0),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(isFirst ? Icons.person : Icons.favorite,
                                    size: 14,
                                    color: isFirst ? Colors.blue : Colors.pink),
                                const SizedBox(width: 4),
                                Text(name,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600)),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text('$cnt 条',
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.grey)),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── 情侣记账：当前身份 ──
          if (provider.coupleMode) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.badge_outlined, size: 18, color: Colors.blue),
                        SizedBox(width: 6),
                        Text('当前身份',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children:
                          List.generate(provider.payerNames.length, (i) {
                        final name = provider.payerNames[i];
                        final selected = provider.currentIdentity == name;
                        final isFirst = i == 0;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => provider.setCurrentIdentity(name),
                            child: Container(
                              margin: EdgeInsets.only(right: i == 0 ? 8 : 0),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: selected
                                    ? const Color(0xFFE3F2FD)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: selected
                                        ? Colors.blue
                                        : Colors.grey.shade300),
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                      isFirst
                                          ? Icons.person
                                          : Icons.favorite,
                                      size: 18,
                                      color: isFirst
                                          ? Colors.blue
                                          : Colors.pink),
                                  const SizedBox(height: 4),
                                  Text(name,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: selected
                                              ? Colors.blue
                                              : Colors.black87)),
                                  if (selected)
                                    const Text('当前身份',
                                        style: TextStyle(
                                            fontSize: 11, color: Colors.blue)),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 8),
                    const Text('登录后选择身份，记账时自动默认为对应身份',
                        style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // ── 情侣记账模式开关 ──
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.favorite, color: Colors.pink, size: 18),
                        Icon(Icons.favorite, color: Colors.blue, size: 18),
                      ],
                    ),
                    title: const Text('情侣记账模式'),
                    subtitle: Text(provider.coupleMode
                        ? '已开启 · 你和${provider.payerNames.last}共同记账'
                        : '关闭 · 只记自己的账'),
                    value: provider.coupleMode,
                    activeColor: Colors.pink,
                    onChanged: (v) => provider.setCoupleMode(v),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Text(
                      '记账时选择"${provider.payerNames[0]}付"或"${provider.payerNames[1]}付"，首页按月分别统计',
                      style:
                          const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Sync status
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    sync.status == SyncStatus.syncing
                        ? Icons.sync
                        : sync.lastSyncTime != null
                            ? Icons.cloud_done
                            : Icons.cloud_off,
                    color: sync.status == SyncStatus.syncing
                        ? Colors.orange
                        : sync.lastSyncTime != null
                            ? AppTheme.primaryGreen
                            : Colors.grey,
                  ),
                  title: Text(
                    sync.status == SyncStatus.syncing
                        ? '同步中...'
                        : sync.lastSyncTime != null
                            ? '已同步'
                            : '未同步',
                  ),
                  subtitle: sync.lastSyncTime != null
                      ? Text(
                          '上次同步: ${sync.lastSyncTime!.substring(0, 19).replaceAll('T', ' ')}',
                          style: const TextStyle(fontSize: 12))
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 账本管理
          Card(
            child: ListTile(
              leading: const Icon(Icons.menu_book, color: Colors.teal),
              title: const Text('账本'),
              subtitle: Text(provider.currentBook?.name ?? '日常账本'),
              trailing: const Icon(Icons.chevron_right, color: Colors.grey),
              onTap: () => _showBookSwitcher(context),
            ),
          ),
          const SizedBox(height: 16),

          // 情侣同步
          Card(
            child: ListTile(
              leading: const Icon(Icons.favorite, color: Colors.pink),
              title: const Text('情侣同步'),
              subtitle: Text(couple.isBound
                  ? '已和 ${couple.partnerLabel ?? '伴侣'} 同步记账'
                  : '两个账号绑定，记账自动同步'),
              trailing: const Icon(Icons.chevron_right, color: Colors.grey),
              onTap: () => _showCouplePanel(context),
            ),
          ),
          const SizedBox(height: 16),

          // 还款提醒
          Card(
            child: ListTile(
              leading: const Icon(Icons.credit_card, color: Colors.deepPurple),
              title: const Text('还款提醒'),
              subtitle: Text(provider.repayments.length > 0
                  ? '${provider.repayments.length} 个待还提醒'
                  : '管理信用卡/贷款还款'),
              trailing: const Icon(Icons.chevron_right, color: Colors.grey),
              onTap: () => _showRepayments(context),
            ),
          ),
          const SizedBox(height: 16),

          // Data management
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.sync, color: Colors.blue),
                  title: const Text('手动同步'),
                  trailing:
                      const Icon(Icons.chevron_right, color: Colors.grey),
                  onTap: () async {
                    final svc = context.read<SyncService>();
                    await svc.incrementalSync();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(svc.lastSyncTime != null
                              ? '同步成功'
                              : '同步失败'),
                          backgroundColor: svc.lastSyncTime != null
                              ? Colors.green
                              : Colors.red,
                        ),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.import_export, color: Colors.grey),
                  title: const Text('导入导出'),
                  trailing:
                      const Icon(Icons.chevron_right, color: Colors.grey),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ImportExportPage()),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.savings_outlined, color: Colors.orange),
                  title: const Text('分类预算'),
                  trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                  onTap: () => _showBudgetManage(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Account
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outline, color: Colors.grey),
                  title: const Text('账号管理'),
                  trailing: Text(
                    auth.email ?? '未登录',
                    style: const TextStyle(color: Colors.grey),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.red),
                  title: const Text('退出登录',
                      style: TextStyle(color: Colors.red)),
                  onTap: () => _showLogoutDialog(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCouplePanel(BuildContext context) async {
    final couple = context.read<CoupleService>();
    final sync = context.read<SyncService>();
    final provider = context.read<AccountingProvider>();
    await couple.loadCouple();
    if (!context.mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(Icons.favorite, color: Colors.pink),
                  SizedBox(width: 8),
                  Text('情侣同步记账',
                      style: TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '两个账号绑定后，各自的记账会自动同步到对方手机。',
                style: TextStyle(fontSize: 13, color: Colors.grey[600]),
              ),
              const SizedBox(height: 20),
              if (couple.isBound) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFCE4EC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle, color: Colors.pink),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '已和 ${couple.partnerLabel ?? '伴侣'} 绑定',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 15),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () async {
                    final ok = await couple.unbind();
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(ok ? '已解除绑定' : (couple.error ?? '解除失败')),
                    ));
                  },
                  child: const Text('解除绑定'),
                ),
              ] else ...[
                ElevatedButton.icon(
                  onPressed: () async {
                    final code = await couple.createInvite();
                    if (!ctx.mounted) return;
                    if (code == null) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(couple.error ?? '生成失败'),
                        backgroundColor: Colors.red.shade400,
                      ));
                      return;
                    }
                    Navigator.pop(ctx);
                    _showInviteCode(context, code);
                  },
                  icon: const Icon(Icons.card_giftcard),
                  label: const Text('生成邀请码（我邀请对方）'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _showJoinDialog(context, couple, sync, provider);
                  },
                  icon: const Icon(Icons.login),
                  label: const Text('我有邀请码（加入对方）'),
                ),
              ],
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  void _showInviteCode(BuildContext context, String code) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('邀请码'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(
              code,
              style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 6,
                  color: Colors.pink),
            ),
            const SizedBox(height: 10),
            Text('把邀请码发给对方，让对方在「情侣同步 → 我有邀请码」里输入',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                textAlign: TextAlign.center),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('知道了')),
        ],
      ),
    );
  }

  Future<void> _showJoinDialog(BuildContext context, CoupleService couple,
      SyncService sync, AccountingProvider provider) async {
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('输入邀请码'),
        content: TextField(
          controller: ctrl,
          textCapitalization: TextCapitalization.characters,
          maxLength: 6,
          decoration: const InputDecoration(
            hintText: '6位邀请码',
            counterText: '',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('绑定')),
        ],
      ),
    );
    if (code == null || code.isEmpty) return;
    final ok = await couple.join(code);
    if (!context.mounted) return;
    if (ok) {
      sync.setPartnerId(couple.partnerId);
      await sync.initialSync();
      await provider.refreshAll();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('绑定成功，双方账单已开始同步'),
        backgroundColor: Colors.green,
      ));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(couple.error ?? '绑定失败'),
        backgroundColor: Colors.red.shade400,
      ));
    }
  }

  Future<void> _showRepayments(BuildContext context) async {
    final provider = context.read<AccountingProvider>();
    await provider.loadRepayments();
    if (!context.mounted) return;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('还款提醒',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            for (final r in provider.repayments)
              ListTile(
                leading:
                    const Icon(Icons.event, color: Colors.deepPurple),
                title: Text(r['accountName'] as String),
                subtitle: Text(
                    '还款日 ${r['dueDate']}${(r['note'] ?? '').isEmpty ? '' : ' · ${r['note']}'}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('¥${(r['amount'] as num).toStringAsFixed(2)}',
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          size: 18, color: Colors.red),
                      onPressed: () async {
                        await provider
                            .deleteRepayment(r['id'] as int);
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          _showRepayments(context);
                        }
                      },
                    ),
                  ],
                ),
              ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.add, color: Colors.deepPurple),
              title: const Text('新增还款提醒'),
              onTap: () => _addRepaymentDialog(ctx, provider),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addRepaymentDialog(BuildContext ctx,
      AccountingProvider provider) async {
    final aCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final dateCtrl = TextEditingController(
        text: DateTime.now()
            .add(const Duration(days: 14))
            .toIso8601String()
            .substring(0, 10));
    final noteCtrl = TextEditingController();
    await showDialog(
      context: ctx,
      builder: (dctx) => AlertDialog(
        title: const Text('新增还款提醒'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: aCtrl,
                  decoration: const InputDecoration(
                      labelText: '账户/名称', hintText: '如：招行信用卡')),
              TextField(
                  controller: amtCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: '应还金额', prefixText: '¥ ')),
              TextField(
                  controller: dateCtrl,
                  decoration: const InputDecoration(labelText: '还款日(YYYY-MM-DD)')),
              TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: '备注(可选)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('取消')),
          TextButton(
              onPressed: () {
                final name = aCtrl.text.trim();
                final amt = double.tryParse(amtCtrl.text);
                final date = dateCtrl.text.trim();
                if (name.isNotEmpty && amt != null && amt > 0) {
                  provider
                      .addRepayment(name, amt, date, noteCtrl.text.trim());
                  Navigator.pop(dctx);
                }
              },
              child: const Text('保存')),
        ],
      ),
    );
  }

  Future<void> _showBudgetManage(BuildContext context) async {
    final provider = context.read<AccountingProvider>();
    await provider.loadCategoryBudgets();
    if (!context.mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (bctx) {
        final budgets = provider.categoryBudgets;
        final cats = [
          ...AccountingProvider.expenseCategories,
          ...budgets.keys.where((k) => !AccountingProvider.expenseCategories.contains(k)),
        ];
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          builder: (ctx, scrollController) => Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text('分类预算（本月）',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: [
                    for (final c in cats) _buildBudgetRow(bctx, provider, c, budgets[c]),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBudgetRow(BuildContext bctx, AccountingProvider provider,
      String cat, double? budget) {
    final spent = provider.categoryExpense[cat] ?? 0.0;
    final pct = (budget ?? 0) > 0 ? spent / budget! : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: GestureDetector(
        onTap: () => _editBudget(bctx, provider, cat, budget),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(cat,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                    const Spacer(),
                    if (budget != null)
                      Text('¥${spent.toStringAsFixed(0)}/¥${budget!.toStringAsFixed(0)}',
                          style: TextStyle(
                              fontSize: 12,
                              color: pct >= 1
                                  ? Colors.red
                                  : Colors.teal)),
                    if (budget == null)
                      Text('未设预算', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pct.clamp(0.0, 1.0).toDouble(),
                    minHeight: 6,
                    backgroundColor: Colors.grey[200],
                    color: pct >= 1
                        ? Colors.red
                        : (pct >= 0.8 ? Colors.orange : Colors.teal),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editBudget(BuildContext bctx, AccountingProvider provider,
      String cat, double? budget) async {
    final ctrl = TextEditingController(
        text: budget != null ? budget.toString() : '');
    final confirm = await showDialog<bool>(
      context: bctx,
      builder: (ctx) => AlertDialog(
        title: Text('$cat · 本月预算'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
              hintText: '输入预算金额',
              prefixText: '¥ '),
        ),
        actions: [
          if (budget != null)
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('删除', style: TextStyle(color: Colors.red))),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('保存')),
        ],
      ),
    );
    if (confirm == null) return;
    if (confirm == false) {
      await provider.deleteCategoryBudget(cat);
    } else {
      final v = double.tryParse(ctrl.text);
      if (v != null && v > 0) {
        await provider.setCategoryBudget(cat, v);
      }
    }
  }

  Future<void> _showBookSwitcher(BuildContext context) async {
    final provider = context.read<AccountingProvider>();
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
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.add, color: Colors.teal),
              title: const Text('新建账本'),
              onTap: () async {
                Navigator.pop(ctx);
                final name = await _promptBookName(context);
                if (name != null && name.isNotEmpty) {
                  await provider.addBook(name);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _promptBookName(BuildContext context) async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新建账本'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: '账本名称'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('创建')),
        ],
      ),
    );
    return name;
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出登录'),
        content: const Text(
            '退出后本地数据仍然保留，下次登录会自动同步。确定退出？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final sync = context.read<SyncService>();
              sync.stopAutoSync();
              sync.setPartnerId(null);
              sync.clearAuth();
              context.read<CoupleService>().setAuth('', '', null);
              final auth = context.read<AuthService>();
              await auth.logout();
            },
            child:
                const Text('退出', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
