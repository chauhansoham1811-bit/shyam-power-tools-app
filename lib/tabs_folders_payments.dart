import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

import 'core.dart';
import 'models.dart';
import 'pdf_engine.dart';

class FoldersTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  final Future<void> Function(JsonMap, String) onCancelInvoice;
  final Future<void> Function(JsonMap) onDeleteCancelled;
  final void Function(String, BusinessData) onUndo;

  const FoldersTab({
    super.key,
    required this.data,
    required this.onSave,
    required this.onCancelInvoice,
    required this.onDeleteCancelled,
    required this.onUndo,
  });

  @override
  State<FoldersTab> createState() => _FoldersTabState();
}

class _FoldersTabState extends State<FoldersTab> {
  String _query = '';
  bool _fyOnly = true;

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final parties = widget.data.parties.where((p) {
      final name = p['name']?.toString().toLowerCase() ?? '';
      final phone = p['phone']?.toString().toLowerCase() ?? '';
      final matchParty = q.isEmpty || name.contains(q) || phone.contains(q);
      final matchBilty = q.isNotEmpty &&
          widget.data.invoices.any((inv) =>
              inv['partyId'] == p['id'] &&
              (inv['biltyNo']?.toString().toLowerCase() ?? '').contains(q));
      return matchParty || matchBilty;
    }).toList();

    final fyStart = DateTime(2026, 4, 1);
    final fyEnd = DateTime(2027, 3, 31);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search Party Folder, Phone or LR No.',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                style: IconButton.styleFrom(backgroundColor: kSkyTint),
                tooltip: 'Add Party',
                icon: const Icon(Icons.person_add, color: kSkyDark),
                onPressed: () => _partyDialog(context, null),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              FilterChip(
                selectedColor: kSkyTint,
                checkmarkColor: kSkyDark,
                label: const Text('FY 2026-27 PDF Filter'),
                selected: _fyOnly,
                onSelected: (v) => setState(() => _fyOnly = v),
              ),
              const Spacer(),
              Text(
                '${parties.length} Parties',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: kInkMuted,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: parties.isEmpty
              ? const GlassEmptyState(
                  icon: Icons.folder_open_rounded,
                  title: 'No Parties Found',
                  subtitle: 'Tap the person "+" icon above to add a party.',
                )
              : ListView.builder(
                  addAutomaticKeepAlives: false,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  cacheExtent: 900,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 125),
                  itemCount: parties.length,
                  itemBuilder: (_, i) {
                    final p = parties[i];
                    final id = p['id'].toString();
                    final bills = widget.data.invoices
                        .where((inv) => inv['partyId'] == id)
                        .toList()
                      ..sort((a, b) => BusinessData.sortTimestampMs(b)
                          .compareTo(BusinessData.sortTimestampMs(a)));
                    final pays = widget.data.payments
                        .where((pay) => pay['partyId'] == id)
                        .toList();
                    final returns = widget.data.creditNotes
                        .where((cn) => cn['partyId'] == id)
                        .toList();
                    final bal = widget.data.partyBalance(id);
                    final avgDays = widget.data.avgCollectionDays(id);
                    final settled = bal <= 0;
                    final promiseDate = p['promiseDate']?.toString() ?? '';

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4.5),
                      child: BouncyTap(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => _openPartyLedgerSheet(
                          context,
                          p,
                          bills,
                          pays,
                          returns,
                          bal,
                        ),
                        child: GlassCard(
                          padding: const EdgeInsets.fromLTRB(12, 12, 8, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.folder_rounded,
                                      color: kSkyPrimary, size: 22),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      p['name'].toString(),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        color: kInkDark,
                                      ),
                                    ),
                                  ),
                                  if (settled) ...[
                                    const SizedBox(width: 6),
                                    StatusBadge.settled(),
                                  ],
                                ],
                              ),
                              if (promiseDate.isNotEmpty && !settled)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    'Promise to Pay: $promiseDate',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFFB45309),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${bills.length} Bills | Avg ${avgDays.toStringAsFixed(0)}d | Bal: ${fmtINR(bal)}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: kInkMuted,
                                        fontWeight: FontWeight.w500,
                                        fontFeatures: [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'WhatsApp Reminder',
                                    icon: const Icon(Icons.chat_rounded,
                                        size: 20, color: Color(0xFF059669)),
                                    onPressed: () {
                                      CounterFeedback.tapLight();
                                      openWhatsAppDirect(
                                        context: context,
                                        phoneRaw: p['phone']?.toString() ?? '',
                                        message: buildStylishWhatsAppReminder(
                                          partyName: p['name'].toString(),
                                          balance: bal,
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Edit Party',
                                    icon: const Icon(Icons.edit_outlined,
                                        size: 20, color: kSkyDark),
                                    onPressed: () => _partyDialog(context, p),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Credit Note',
                                    icon: const Icon(
                                      Icons.assignment_return_outlined,
                                      size: 20,
                                      color: kInkMuted,
                                    ),
                                    onPressed: () =>
                                        _creditNoteDialog(context, p),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Ledger PDF',
                                    icon: const Icon(Icons.picture_as_pdf,
                                        size: 20, color: kSkyPrimary),
                                    onPressed: () async {
                                      final bytes =
                                          await buildPartyLedgerPdfBytes(
                                        p,
                                        bills,
                                        pays,
                                        returns,
                                        bal,
                                        rangeLabel: _fyOnly
                                            ? 'FY 2026-27 (01-04-2026 to 31-03-2027)'
                                            : 'All Dates',
                                        startDate: _fyOnly ? fyStart : null,
                                        endDate: _fyOnly ? fyEnd : null,
                                      );
                                      await Printing.sharePdf(
                                        bytes: bytes,
                                        filename: '${p['name']}_ledger.pdf',
                                      );
                                    },
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Remove Party',
                                    icon: const Icon(Icons.delete_outline,
                                        size: 20, color: Colors.redAccent),
                                    onPressed: () async {
                                      final ok = await showGlassDialog<bool>(
                                        context: context,
                                        builder: (_) => AlertDialog(
                                          title: Text('Remove ${p['name']}?'),
                                          content: const Text(
                                              'You can Undo right after.'),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context, false),
                                              child: const Text('Cancel'),
                                            ),
                                            FilledButton(
                                              onPressed: () =>
                                                  Navigator.pop(context, true),
                                              child: const Text('Remove'),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (ok != true) return;
                                      CounterFeedback.warningMedium();
                                      final prev = widget.data;
                                      final next = widget.data.parties
                                          .where((e) => e['id'] != id)
                                          .toList();
                                      await widget.onSave(
                                          widget.data.copyWith(parties: next));
                                      widget.onUndo('${p['name']}', prev);
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _creditNoteDialog(BuildContext context, JsonMap party) async {
    final amtCtrl = TextEditingController();
    final reasonCtrl = TextEditingController(text: 'Sales Return');
    DateTime selectedDate = todayDateOnly();

    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Credit Note — ${party['name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: amtCtrl,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Return Amount'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(labelText: 'Reason'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today, size: 15),
                label: Text(
                  'Date: ${DateFormat('dd-MM-yyyy').format(selectedDate)}',
                ),
                onPressed: () async {
                  final today = todayDateOnly();
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: selectedDate.isAfter(today)
                        ? today
                        : selectedDate,
                    firstDate: DateTime(2024, 1, 1),
                    lastDate: today,
                  );
                  if (picked != null && !isFutureDate(picked)) {
                    setLocal(() => selectedDate = picked);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
    if (ok != true || amt <= 0) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final pId = party['id'].toString();
    final nextNotes = [
      {
        'id': 'cn_$nowMs',
        'createdAtMs': nowMs,
        'updatedAtMs': nowMs,
        'partyId': pId,
        'date': DateFormat('yyyy-MM-dd').format(selectedDate),
        'amount': amt,
        'reason': reasonCtrl.text.trim(),
      },
      ...widget.data.creditNotes,
    ];
    final updatedParty = {...party, 'updatedAtMs': nowMs};
    final nextParties = List<JsonMap>.from(widget.data.parties)
      ..removeWhere((e) => e['id'].toString() == pId)
      ..insert(0, updatedParty);

    CounterFeedback.billSaved();
    await widget.onSave(
      widget.data.copyWith(creditNotes: nextNotes, parties: nextParties),
    );
  }

  void _openPartyLedgerSheet(
    BuildContext context,
    JsonMap party,
    List<JsonMap> bills,
    List<JsonMap> pays,
    List<JsonMap> returns,
    double bal,
  ) {
    final reminderText = buildStylishWhatsAppReminder(
      partyName: party['name'].toString(),
      balance: bal,
    );

    showGlassSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        builder: (_, ctrl) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${party['name']} Ledger',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Open in WhatsApp',
                        icon: const Icon(Icons.chat_rounded,
                            color: Color(0xFF059669)),
                        onPressed: () => openWhatsAppDirect(
                          context: context,
                          phoneRaw: party['phone']?.toString() ?? '',
                          message: reminderText,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Share Ledger PDF',
                        icon: const Icon(Icons.share, color: kSkyDark),
                        onPressed: () async {
                          final bytes = await buildPartyLedgerPdfBytes(
                            party,
                            bills,
                            pays,
                            returns,
                            bal,
                          );
                          await Printing.sharePdf(
                            bytes: bytes,
                            filename: '${party['name']}_ledger.pdf',
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
              Text(
                'Balance: ${fmtINR(bal)} | Ph: ${party['phone'] ?? '-'}',
                style: const TextStyle(
                  color: kSkyDark,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const Divider(),
              Expanded(
                child: ListView(
                  controller: ctrl,
                  physics: const BouncingScrollPhysics(),
                  children: [
                    if (bills.isEmpty && pays.isEmpty && returns.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'No ledger transactions yet.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: kInkMuted),
                        ),
                      ),
                    ...bills.map((inv) {
                      final cancelled = BusinessData.isCancelled(inv);
                      return ListTile(
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${inv['billNo']} (${inv['date']})',
                                style: TextStyle(
                                  decoration: cancelled
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                            if (cancelled) StatusBadge.cancelled(),
                          ],
                        ),
                        subtitle: Text(
                          'LR: ${inv['biltyNo'] ?? '-'} | ${fmtINR((inv['grandTotal'] as num?) ?? 0)}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.preview_rounded,
                                  color: kSkyDark),
                              onPressed: () =>
                                  openInvoicePreviewDialog(context, inv),
                            ),
                            if (cancelled)
                              IconButton(
                                tooltip: 'Permanently Delete',
                                icon: const Icon(Icons.delete_forever_rounded,
                                    color: Colors.redAccent),
                                onPressed: () async {
                                  await widget.onDeleteCancelled(inv);
                                  if (context.mounted) Navigator.pop(context);
                                },
                              )
                            else
                              IconButton(
                                tooltip: 'Cancel Bill',
                                icon: const Icon(Icons.block,
                                    color: Colors.redAccent),
                                onPressed: () async {
                                  await widget.onCancelInvoice(
                                    inv,
                                    'Cancelled from ledger',
                                  );
                                  if (context.mounted) Navigator.pop(context);
                                },
                              ),
                          ],
                        ),
                      );
                    }),
                    ...pays.map((pay) => ListTile(
                          leading: const Icon(Icons.payments_rounded,
                              color: Color(0xFF059669)),
                          title: Text(
                            'Payment — ${fmtINR((pay['amount'] as num?) ?? 0)}',
                          ),
                          subtitle: Text(
                            '${pay['date']} | ${pay['note'] ?? ''} ${pay['allocNote'] ?? ''}'
                                .trim(),
                          ),
                        )),
                    ...returns.map((cn) => ListTile(
                          leading: const Icon(Icons.assignment_return,
                              color: kSkyPrimary),
                          title: Text(
                            'Credit Note — ${fmtINR((cn['amount'] as num?) ?? 0)}',
                          ),
                          subtitle:
                              Text('${cn['date']} | ${cn['reason'] ?? ''}'),
                        )),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _partyDialog(BuildContext context, JsonMap? existing) async {
    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final phoneCtrl =
        TextEditingController(text: existing?['phone']?.toString() ?? '');
    final openCtrl = TextEditingController(
      text: (existing?['openingBalance'] ?? 0).toString(),
    );
    final limitCtrl = TextEditingController(
      text: (existing?['creditLimit'] ?? 0).toString(),
    );
    final promiseCtrl = TextEditingController(
      text: existing?['promiseDate']?.toString() ?? '',
    );

    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Add Party' : 'Edit Party'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: existing == null,
                decoration: const InputDecoration(labelText: 'Party Name'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      enableInteractiveSelection: true,
                      decoration: const InputDecoration(labelText: 'Phone'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filledTonal(
                    tooltip: 'Paste & Clean Digits',
                    icon: const Icon(Icons.content_paste_go_rounded),
                    onPressed: () async {
                      final clip =
                          await Clipboard.getData(Clipboard.kTextPlain);
                      final source = (clip?.text?.trim().isNotEmpty ?? false)
                          ? clip!.text!
                          : phoneCtrl.text;
                      phoneCtrl.text = cleanPhoneDigits(source);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: openCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Opening Balance'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: limitCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Credit Limit (0 = No Limit)',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: promiseCtrl,
                decoration: const InputDecoration(
                  labelText: 'Promise-to-Pay Date (Optional)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final nextParty = <String, dynamic>{
      'id': existing?['id'] ?? 'p_$nowMs',
      'createdAtMs': existing?['createdAtMs'] ?? nowMs,
      'updatedAtMs': nowMs,
      'name': nameCtrl.text.trim(),
      'phone': cleanPhoneDigits(phoneCtrl.text),
      'openingBalance': double.tryParse(openCtrl.text.trim()) ?? 0,
      'creditLimit': double.tryParse(limitCtrl.text.trim()) ?? 0,
      'promiseDate': promiseCtrl.text.trim(),
    };

    final list = List<JsonMap>.from(widget.data.parties)
      ..removeWhere((e) => e['id'] == nextParty['id'])
      ..insert(0, nextParty);
    CounterFeedback.billSaved();
    await widget.onSave(widget.data.copyWith(parties: list));
  }
}

class PaymentsTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;

  const PaymentsTab({
    super.key,
    required this.data,
    required this.onSave,
  });

  @override
  State<PaymentsTab> createState() => _PaymentsTabState();
}

class _PaymentsTabState extends State<PaymentsTab> {
  String _query = '';
  bool _pendingOnly = true;
  bool _sortByRecent = true;

  @override
  Widget build(BuildContext context) {
    final buckets = widget.data.agingBuckets();
    final q = _query.trim().toLowerCase();
    final rows = widget.data.parties
        .map((p) {
          final id = p['id'].toString();
          return (
            party: p,
            balance: widget.data.partyBalance(id),
            activityMs: widget.data.partyLastActivityMs(id),
          );
        })
        .where((r) {
          final name = r.party['name']?.toString().toLowerCase() ?? '';
          if (q.isNotEmpty && !name.contains(q)) return false;
          if (_pendingOnly && r.balance <= 0) return false;
          return true;
        })
        .toList()
      ..sort((a, b) => _sortByRecent
          ? b.activityMs.compareTo(a.activityMs)
          : b.balance.compareTo(a.balance));

    final totalPending =
        rows.fold<double>(0, (s, r) => s + (r.balance > 0 ? r.balance : 0));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Chip(
                  backgroundColor: kSkyTint,
                  label: Text(
                    '0-21d: ${fmtINR(buckets['0-21'] ?? 0)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Chip(
                  backgroundColor: const Color(0xFFFFFBEB),
                  label: Text(
                    '22-45d: ${fmtINR(buckets['22-45'] ?? 0)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Chip(
                  backgroundColor: const Color(0xFFFEF2F2),
                  label: Text(
                    '45+d: ${fmtINR(buckets['45+'] ?? 0)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: TextField(
            decoration: const InputDecoration(
              labelText: 'Search Party to Check Balance or Collect',
              prefixIcon: Icon(Icons.search),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Pending: ${fmtINR(totalPending)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: kSkyDark,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              FilterChip(
                visualDensity: VisualDensity.compact,
                selectedColor: kSkyTint,
                checkmarkColor: kSkyDark,
                label: Text(_sortByRecent ? 'Recent Top' : 'Due Top',
                    style: const TextStyle(fontSize: 11.5)),
                selected: _sortByRecent,
                onSelected: (v) => setState(() => _sortByRecent = v),
              ),
              const SizedBox(width: 6),
              FilterChip(
                visualDensity: VisualDensity.compact,
                selectedColor: kSkyTint,
                checkmarkColor: kSkyDark,
                label: const Text('Pending Only',
                    style: TextStyle(fontSize: 11.5)),
                selected: _pendingOnly,
                onSelected: (v) => setState(() => _pendingOnly = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            addAutomaticKeepAlives: false,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            cacheExtent: 900,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 125),
            children: [
              if (rows.isEmpty)
                const GlassEmptyState(
                  icon: Icons.verified_rounded,
                  title: 'All Clear!',
                  subtitle: 'No pending party balances match your filter.',
                )
              else
                ...rows.map((r) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3.5),
                      child: GlassCard(
                        radius: 18,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  r.party['name'].toString(),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                              if (r.balance <= 0) StatusBadge.settled(),
                            ],
                          ),
                          subtitle: Text(
                            'Balance: ${fmtINR(r.balance)}',
                            style: const TextStyle(
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'WhatsApp Reminder',
                                icon: const Icon(Icons.chat_rounded,
                                    color: Color(0xFF059669)),
                                onPressed: () {
                                  CounterFeedback.tapLight();
                                  openWhatsAppDirect(
                                    context: context,
                                    phoneRaw:
                                        r.party['phone']?.toString() ?? '',
                                    message: buildStylishWhatsAppReminder(
                                      partyName: r.party['name'].toString(),
                                      balance: r.balance,
                                    ),
                                  );
                                },
                              ),
                              FilledButton.tonal(
                                style: FilledButton.styleFrom(
                                  backgroundColor: kSkyTint,
                                  foregroundColor: kSkyDark,
                                ),
                                onPressed: () =>
                                    _collectDialog(context, r.party),
                                child: const Text('Collect'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )),
              if (widget.data.payments.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Payment History (Newest First · Edit / Undo)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 4),
                ...widget.data.payments.take(30).map((pay) {
                  final partyName = widget.data.parties
                      .firstWhere((e) => e['id'] == pay['partyId'],
                          orElse: () => const {'name': 'Party'})['name']
                      .toString();
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3.5),
                    child: GlassCard(
                      radius: 18,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '$partyName — ${fmtINR((pay['amount'] as num?) ?? 0)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        subtitle: Text(
                          '${pay['date']} | ${pay['note'] ?? ''} ${pay['allocNote'] ?? ''}'
                              .trim(),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit Payment',
                              icon: const Icon(Icons.edit_outlined,
                                  color: kSkyDark),
                              onPressed: () => _editPaymentDialog(context, pay),
                            ),
                            IconButton(
                              tooltip: 'Undo Payment',
                              icon: const Icon(Icons.undo, color: kSkyPrimary),
                              onPressed: () async {
                                final confirm = await showGlassDialog<bool>(
                                  context: context,
                                  builder: (_) => AlertDialog(
                                    title: const Text('Undo Payment?'),
                                    content: Text(
                                      'Remove payment of ${fmtINR((pay['amount'] as num?) ?? 0)} for $partyName?',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('Cancel'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('Remove'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirm != true) return;
                                CounterFeedback.warningMedium();
                                final next = widget.data.payments
                                    .where((e) => e['id'] != pay['id'])
                                    .toList();
                                await widget.onSave(
                                  widget.data.copyWith(payments: next),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _editPaymentDialog(BuildContext context, JsonMap pay) async {
    final amtCtrl =
        TextEditingController(text: (pay['amount'] ?? 0).toString());
    final noteCtrl = TextEditingController(text: pay['note']?.toString() ?? '');
    DateTime selectedDate =
        parseStrictIsoDate(pay['date']?.toString() ?? '') ?? todayDateOnly();

    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Edit Payment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: amtCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Mode / Note'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today, size: 15),
                label: Text(
                  'Date: ${DateFormat('dd-MM-yyyy').format(selectedDate)}',
                ),
                onPressed: () async {
                  final today = todayDateOnly();
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: selectedDate.isAfter(today)
                        ? today
                        : selectedDate,
                    firstDate: DateTime(2024, 1, 1),
                    lastDate: today,
                  );
                  if (picked != null && !isFutureDate(picked)) {
                    setLocal(() => selectedDate = picked);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
    final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
    if (ok != true || amt <= 0) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final updatedPay = {
      ...pay,
      'amount': amt,
      'note': noteCtrl.text.trim(),
      'date': DateFormat('yyyy-MM-dd').format(selectedDate),
      'updatedAtMs': nowMs,
    };
    final list = List<JsonMap>.from(widget.data.payments)
      ..removeWhere((e) => e['id'] == pay['id'])
      ..insert(0, updatedPay);
    CounterFeedback.billSaved();
    await widget.onSave(widget.data.copyWith(payments: list));
  }

  Future<void> _collectDialog(BuildContext context, JsonMap party) async {
    final pId = party['id'].toString();
    final partyBills = widget.data.invoices
        .where((i) => !BusinessData.isCancelled(i) && i['partyId'] == pId)
        .toList();
    String allocBill =
        partyBills.isEmpty ? 'General' : partyBills.first['billNo'].toString();
    DateTime selectedDate = todayDateOnly();

    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController(text: 'Cash / UPI');
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Collect — ${party['name']}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: amtCtrl,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Amount'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'Mode / Note'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today, size: 15),
                  label: Text(
                    'Date: ${DateFormat('dd-MM-yyyy').format(selectedDate)}',
                  ),
                  onPressed: () async {
                    final today = todayDateOnly();
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: selectedDate.isAfter(today)
                          ? today
                          : selectedDate,
                      firstDate: DateTime(2024, 1, 1),
                      lastDate: today,
                    );
                    if (picked != null && !isFutureDate(picked)) {
                      setLocal(() => selectedDate = picked);
                    }
                  },
                ),
                if (partyBills.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: allocBill,
                    decoration: const InputDecoration(
                      labelText: 'Allocate Against Bill',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: 'General',
                        child: Text('General Account'),
                      ),
                      ...partyBills.map((b) => DropdownMenuItem(
                            value: b['billNo'].toString(),
                            child: Text('${b['billNo']} (${b['date']})'),
                          )),
                    ],
                    onChanged: (v) =>
                        setLocal(() => allocBill = v ?? 'General'),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
    if (ok != true || amt <= 0) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final nextPay = <String, dynamic>{
      'id': 'pay_$nowMs',
      'createdAtMs': nowMs,
      'updatedAtMs': nowMs,
      'partyId': pId,
      'date': DateFormat('yyyy-MM-dd').format(selectedDate),
      'amount': amt,
      'note': noteCtrl.text.trim(),
      'allocNote': allocBill == 'General' ? '' : '(For $allocBill)',
    };
    final updatedParty = {...party, 'updatedAtMs': nowMs};
    final nextParties = List<JsonMap>.from(widget.data.parties)
      ..removeWhere((e) => e['id'].toString() == pId)
      ..insert(0, updatedParty);

    CounterFeedback.billSaved();
    await widget.onSave(
      widget.data.copyWith(
        parties: nextParties,
        payments: [nextPay, ...widget.data.payments],
      ),
    );
  }
}
