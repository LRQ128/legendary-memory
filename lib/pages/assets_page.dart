import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/accounting_provider.dart';
import '../theme/app_theme.dart';
import '../models/transaction.dart';

class AssetsPage extends StatelessWidget {
  const AssetsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AccountingProvider>(context);
    final accounts = provider.accounts;

    double net = 0, pos = 0, neg = 0;
    for (final a in accounts) {
      net += a.balance;
      if (a.balance >= 0) {
        pos += a.balance;
      } else {
        neg += a.balance;
      }
    }

    return RefreshIndicator(
      onRefresh: () => provider.refreshAll(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 净资产卡片
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF4CAF50), Color(0xFF66BB6A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                const Text('净资产(元)',
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 8),
                Text(net.toStringAsFixed(2),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _AssetStatItem(
                        label: '总资产', value: pos.toStringAsFixed(2)),
                    _AssetStatItem(
                        label: '负资产', value: neg.toStringAsFixed(2)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Row(
            children: [
              const Text('我的账户',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text('${accounts.length} 个',
                  style: TextStyle(fontSize: 12, color: Colors.grey[500])),
            ],
          ),
          const SizedBox(height: 8),

          if (accounts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.account_balance_wallet_outlined,
                        size: 64, color: Colors.grey[300]),
                    const SizedBox(height: 12),
                    Text('你还没有任何账户',
                        style:
                            TextStyle(color: Colors.grey[500], fontSize: 15)),
                    const SizedBox(height: 4),
                    Text('记账时会自动创建账户并累计余额',
                        style:
                            TextStyle(color: Colors.grey[400], fontSize: 13)),
                  ],
                ),
              ),
            )
          else
            ...accounts.map((a) => _AccountTile(account: a)),
        ],
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  final AccountModel account;
  const _AccountTile({required this.account});

  @override
  Widget build(BuildContext context) {
    final positive = account.balance >= 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: positive
              ? const Color(0xFFE8F5E9)
              : const Color(0xFFFFEBEE),
          child: Icon(
            account.type == 'credit'
                ? Icons.credit_card
                : Icons.account_balance_wallet,
            color: positive ? AppTheme.primaryGreen : Colors.red,
            size: 20,
          ),
        ),
        title: Text(account.name,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        subtitle: Text(account.type == 'credit' ? '信用卡' : '资产账户',
            style: TextStyle(fontSize: 11, color: Colors.grey[500])),
        trailing: Text(
          '¥${account.balance.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: positive ? AppTheme.primaryGreen : Colors.red,
          ),
        ),
      ),
    );
  }
}

class _AssetStatItem extends StatelessWidget {
  final String label;
  final String value;
  const _AssetStatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 2),
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold)),
      ],
    );
  }
}
