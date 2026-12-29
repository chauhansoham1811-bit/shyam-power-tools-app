import 'dart:typed_data';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'core.dart';
import 'models.dart';
import 'pdf_engine.dart';

double _round2(double v) => double.parse(v.toStringAsFixed(2));

int? _avgCollectionDays(BusinessData d, String partyId) {
  final bills = d.invoices
      .where((i) => !BusinessData.isCancelled(i) && i['partyId'] == partyId)
      .map((i) => DateTime.tryParse(i['date']?.toString() ?? ''))
      .whereType<DateTime>()
      .toList()
    ..sort();
  final pays = d.payments
      .where((p) =>
          p['partyId'] == partyId &&
          ((p['amount'] as num?)?.toDouble() ?? 0) > 0)
      .map((p) => DateTime.tryParse(p['date']?.toString() ?? ''))
      .whereType<DateTime>()
      .toList()
    ..sort();

  if (bills.isEmpty || pays.isEmpty) return null;
  int totalDays = 0;
  int count = 0;
  for (final p in pays) {
    DateTime? matchedBill;
    for (final b in bills) {
      if (!b.isAfter(p)) matchedBill = b;
    }
    if (matchedBill != null) {
      final diff = p.difference(matchedBill).inDays;
      if (diff >= 0 && diff <= 365) {
        totalDays += diff;
        count++;
      }
    }
  }
  if (count == 0) return null;
  return (totalDays / count).round();
}

Future<Uint8List> _buildPartyStatementPdf({
  required BusinessData data,
  required JsonMap party,
}) async {
  final partyId = party['id'].toString();
  final partyName = party['name']?.toString() ?? 'Party';
  final phone = party['phone']?.toString() ?? '';
  final city = party['city']?.toString() ?? '';
  final opening = _round2((party['openingBalance'] as num?)?.toDouble() ?? 0);
  final closing = data.partyBalance(partyId);
  final todayDisp = DateFormat('dd-MM-yyyy').format(DateTime.now());

  final List<JsonMap> entries = [];
  for (final inv in data.invoices) {
    if (BusinessData.isCancelled(inv) || inv['partyId'] != partyId) continue;
    entries.add({
      'date': inv['date']?.toString() ?? '',
      'ref': inv['billNo']?.toString() ?? 'Bill',
      'desc':
          'Invoice${(inv['biltyNo']?.toString().isNotEmpty ?? false) ? ' (LR: ${inv['biltyNo']})' : ''}',
      'debit': _round2((inv['grandTotal'] as num?)?.toDouble() ?? 0),
      'credit': 0.0,
    });
  }
  for (final p in data.payments) {
    if (p['partyId'] != partyId) continue;
    final amt = _round2((p['amount'] as num?)?.toDouble() ?? 0);
    final note = p['note']?.toString() ?? '';
    if (amt < 0) {
      entries.add({
        'date': p['date']?.toString() ?? '',
        'ref': 'REFUND',
        'desc':
            'Advance Refund (${p['mode'] ?? 'Cash'})${note.isNotEmpty ? ' - $note' : ''}',
        'debit': amt.abs(),
        'credit': 0.0,
      });
    } else {
      entries.add({
        'date': p['date']?.toString() ?? '',
        'ref': p['mode']?.toString() ?? 'Cash',
        'desc': 'Payment${note.isNotEmpty ? ' - $note' : ''}',
        'debit': 0.0,
        'credit': amt,
      });
    }
  }
  for (final c in data.creditNotes) {
    if (c['partyId'] != partyId) continue;
    entries.add({
      'date': c['date']?.toString() ?? '',
      'ref': 'CN',
      'desc':
          'Credit Note${(c['reason']?.toString().isNotEmpty ?? false) ? ' - ${c['reason']}' : ''}',
      'debit': 0.0,
      'credit': _round2((c['amount'] as num?)?.toDouble() ?? 0),
    });
  }
  entries.sort((a, b) => a['date'].toString().compareTo(b['date'].toString()));

  double running = opening;
  final List<List<String>> rows = [
    [
      '-',
      'OPENING',
      'Opening Balance',
      opening > 0 ? fmtPdfRs(opening) : '-',
      opening < 0 ? fmtPdfRs(opening.abs()) : '-',
      '${fmtPdfRs(running.abs())} ${running >= 0 ? 'Dr' : 'Cr'}',
    ],
  ];

  for (final e in entries) {
    final dr = (e['debit'] as num).toDouble();
    final cr = (e['credit'] as num).toDouble();
    running = _round2(running + dr - cr);
    rows.add([
      e['date'].toString(),
      e['ref'].toString(),
      e['desc'].toString(),
      dr > 0 ? fmtPdfRs(dr) : '-',
      cr > 0 ? fmtPdfRs(cr) : '-',
      '${fmtPdfRs(running.abs())} ${running >= 0 ? 'Dr' : 'Cr'}',
    ]);
  }

  pw.Widget tblCell(
    String text, {
    bool bold = false,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 8.5,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  final tableRows = <pw.TableRow>[
    pw.TableRow(
      repeat: true,
      decoration: const pw.BoxDecoration(color: PdfColors.grey200),
      children: [
        tblCell('Date', bold: true),
        tblCell('Ref', bold: true),
        tblCell('Particulars', bold: true),
        tblCell('Debit', bold: true, align: pw.TextAlign.right),
        tblCell('Credit', bold: true, align: pw.TextAlign.right),
        tblCell('Balance', bold: true, align: pw.TextAlign.right),
      ],
    ),
    ...rows.map(
      (r) => pw.TableRow(
        children: [
          tblCell(r[0]),
          tblCell(r[1]),
          tblCell(r[2]),
          tblCell(r[3], align: pw.TextAlign.right),
          tblCell(r[4], align: pw.TextAlign.right),
          tblCell(r[5], align: pw.TextAlign.right),
        ],
      ),
    ),
  ];

  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      build: (_) => [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  kFirmName,
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(kFirmAddress, style: const pw.TextStyle(fontSize: 10)),
                pw.Text('Ph: $kFirmPhones',
                    style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  'ACCOUNT STATEMENT',
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text('Date: $todayDisp',
                    style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
          ],
        ),
        pw.Divider(),
        pw.SizedBox(height: 6),
        pw.Text(
          'Party: $partyName${phone.isNotEmpty ? ' | Ph: $phone' : ''}${city.isNotEmpty ? ' | $city' : ''}',
          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          closing > 0
              ? 'Closing Balance (Pending Due): ${fmtPdfRs(closing)}'
              : (closing < 0
                  ? 'Closing Balance (Advance / Credit): ${fmtPdfRs(closing.abs())}'
                  : 'Closing Balance: Settled (Rs. 0)'),
          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          columnWidths: const {
            0: pw.FixedColumnWidth(58),
            1: pw.FixedColumnWidth(52),
            2: pw.FlexColumnWidth(2.6),
            3: pw.FixedColumnWidth(62),
            4: pw.FixedColumnWidth(62),
            5: pw.FixedColumnWidth(72),
          },
          children: tableRows,
        ),
      ],
    ),
  );
  return doc.save();
}

class FoldersTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  final Future<void> Function(JsonMap, String) onCancelInvoice;
  final Future<void> Function(JsonMap)? onReopenInvoice;
  final Future<void> Function(JsonMap)? onEditInvoice;
  final Future<void> Function(JsonMap) onDeleteCancelled;
  final void Function(String, BusinessData) onUndo;

  const FoldersTab({
    super.key,
    required this.data,
    required this.onSave,
    required this.onCancelInvoice,
    this.onReopenInvoice,
    this.onEditInvoice,
    required this.onDeleteCancelled,
    required this.onUndo,
  });

  @override
  State<FoldersTab> createState() => _FoldersTabState();
}

class _FoldersTabState extends State<FoldersTab> {
  String _query = '';
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final overduePartyIds = d
        .overdueInvoices21Days()
        .map((i) => i['partyId']?.toString() ?? '')
        .toSet();
    final q = _query.trim().toLowerCase();

    final list = d.parties.where((p) {
      final id = p['id'].toString();
      final bal = d.partyBalance(id);
      if (_filter == 'Due' && bal <= 0) return false;
      if (_filter == 'Advance' && bal >= 0) return false;
      if (_filter == 'Overdue' && !overduePartyIds.contains(id)) return false;
      if (q.isEmpty) return true;
      final name = p['name']?.toString().toLowerCase() ?? '';
      final phone = p['phone']?.toString().toLowerCase() ?? '';
      final city = p['city']?.toString().toLowerCase() ?? '';
      return name.contains(q) || phone.contains(q) || city.contains(q);
    }).toList()
      ..sort((a, b) => d
          .partyLastActivityMs(b['id'].toString())
          .compareTo(d.partyLastActivityMs(a['id'].toString())));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search Party Name, Phone or City',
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
                icon: const Icon(Icons.person_add_alt_1_rounded,
                    color: kSkyDark),
                onPressed: () => _partyDialog(context, null),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (final f in const ['All', 'Due', 'Advance', 'Overdue'])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    selectedColor: kSkyTint,
                    label: Text(
                      f == 'Due'
                          ? 'Pending Due'
                          : (f == 'Advance' ? 'Advance / Credit' : f),
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const GlassEmptyState(
                  icon: Icons.folder_shared_rounded,
                  title: 'No Parties Found',
                  subtitle: 'Tap the "+" button above to add a party folder.',
                )
              : ListView.builder(
                  addAutomaticKeepAlives: false,
                  cacheExtent: 900,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 125),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final p = list[i];
                    final id = p['id'].toString();
                    final bal = d.partyBalance(id);
                    final isOverdue = overduePartyIds.contains(id);
                    final avgDays = _avgCollectionDays(d, id);
                    final creditLimit =
                        (p['creditLimit'] as num?)?.toDouble() ?? 0;
                    final overLimit = creditLimit > 0 && bal > creditLimit;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: BouncyTap(
                        onTap: () => _openPartyFolderSheet(context, p),
                        child: GlassCard(
                          radius: 18,
                          borderColor: (isOverdue || overLimit)
                              ? const Color(0xFFFECACA)
                              : null,
                          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: bal < 0
                                      ? const Color(0xFFECFDF5)
                                      : (isOverdue
                                          ? const Color(0xFFFEF2F2)
                                          : kSkyTint),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(
                                  Icons.folder_rounded,
                                  color: bal < 0
                                      ? const Color(0xFF047857)
                                      : (isOverdue
                                          ? Colors.redAccent
                                          : kSkyDark),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            p['name'].toString(),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14.5,
                                              color: kInkDark,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (bal < 0)
                                          const StatusBadge(
                                            label: 'ADVANCE',
                                            bgColor: Color(0xFFECFDF5),
                                            borderColor: Color(0xFFA7F3D0),
                                            textColor: Color(0xFF047857),
                                          )
                                        else if (bal == 0)
                                          StatusBadge.settled()
                                        else if (isOverdue)
                                          const StatusBadge(
                                            label: '21D+ DUE',
                                            bgColor: Color(0xFFFEF2F2),
                                            borderColor: Color(0xFFFECACA),
                                            textColor: Color(0xFFB91C1C),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${(p['phone']?.toString().isNotEmpty ?? false) ? p['phone'] : 'No phone'}${(p['city']?.toString().isNotEmpty ?? false) ? ' · ${p['city']}' : ''}${avgDays != null ? ' · Avg ${avgDays}d' : ''}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: kInkMuted,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      bal > 0
                                          ? 'Pending Due: ${fmtINR(bal)}'
                                          : (bal < 0
                                              ? 'Advance / Credit: ${fmtINR(bal.abs())}'
                                              : 'Settled (₹0)'),
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: bal > 0
                                            ? const Color(0xFFB45309)
                                            : (bal < 0
                                                ? const Color(0xFF047857)
                                                : kInkMuted),
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'WhatsApp Reminder',
                                icon: const Icon(Icons.chat_rounded,
                                    size: 20, color: Color(0xFF059669)),
                                onPressed: () => openWhatsAppDirect(
                                  context: context,
                                  phoneRaw: p['phone']?.toString() ?? '',
                                  message: buildStylishWhatsAppReminder(
                                    partyName: p['name'].toString(),
                                    balance: bal,
                                  ),
                                ),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (action) async {
                                  if (action == 'edit') {
                                    await _partyDialog(context, p);
                                  } else if (action == 'delete') {
                                    await _deleteParty(context, p);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                      value: 'edit', child: Text('Edit Party')),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Remove Party',
                                        style:
                                            TextStyle(color: Colors.redAccent)),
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

  Future<void> _deleteParty(BuildContext context, JsonMap p) async {
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Remove ${p['name']}?'),
        content: const Text(
          'Party folder will be removed from the list. You can tap Undo right after.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    CounterFeedback.warningMedium();
    final prev = widget.data;
    final next =
        widget.data.parties.where((e) => e['id'] != p['id']).toList();
    await widget.onSave(widget.data.copyWith(parties: next));
    widget.onUndo('${p['name']}', prev);
  }

  Future<void> _partyDialog(BuildContext context, JsonMap? existing) async {
    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final phoneCtrl =
        TextEditingController(text: existing?['phone']?.toString() ?? '');
    final cityCtrl =
        TextEditingController(text: existing?['city']?.toString() ?? '');
    final openCtrl = TextEditingController(
      text: (existing?['openingBalance'] ?? 0).toString(),
    );
    final limitCtrl = TextEditingController(
      text: (existing?['creditLimit'] ?? 0).toString(),
    );

    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(existing == null ? 'Add New Party' : 'Edit Party'),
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
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration:
                    const InputDecoration(labelText: 'Mobile / WhatsApp No.'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: cityCtrl,
                decoration:
                    const InputDecoration(labelText: 'Area / City (Optional)'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: openCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Opening Bal',
                        hintText: '- for Advance',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: limitCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Credit Limit'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final JsonMap nextParty = {
      'id': existing?['id'] ?? 'party_$nowMs',
      'createdAtMs': existing?['createdAtMs'] ?? nowMs,
      'updatedAtMs': nowMs,
      'name': nameCtrl.text.trim(),
      'phone': cleanPhoneDigits(phoneCtrl.text.trim()),
      'city': cityCtrl.text.trim(),
      'openingBalance': _round2(double.tryParse(openCtrl.text.trim()) ?? 0),
      'creditLimit': _round2(
        (double.tryParse(limitCtrl.text.trim()) ?? 0).clamp(0.0, 999999999.0),
      ),
    };

    final list = List<JsonMap>.from(widget.data.parties)
      ..removeWhere((e) => e['id'] == nextParty['id'])
      ..insert(0, nextParty);
    CounterFeedback.billSaved();
    await widget.onSave(widget.data.copyWith(parties: list));
  }

  void _openPartyFolderSheet(BuildContext context, JsonMap party) {
    final partyId = party['id'].toString();
    BusinessData currentData = widget.data;
    bool busy = false;

    showGlassSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (innerCtx, setLocal) {
          final bal = currentData.partyBalance(partyId);
          final partyBills = currentData.invoices
              .where((i) => i['partyId'] == partyId)
              .toList();
          final partyPays = currentData.payments
              .where((p) => p['partyId'] == partyId)
              .toList();
          final partyCns = currentData.creditNotes
              .where((c) => c['partyId'] == partyId)
              .toList();

          return SizedBox(
            height: MediaQuery.of(innerCtx).size.height * 0.88,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              party['name'].toString(),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: kInkDark,
                              ),
                            ),
                            Text(
                              bal > 0
                                  ? 'Pending Due: ${fmtINR(bal)}'
                                  : (bal < 0
                                      ? 'Advance / Credit: ${fmtINR(bal.abs())}'
                                      : 'Settled (₹0)'),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: bal > 0
                                    ? const Color(0xFFB45309)
                                    : const Color(0xFF047857),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Share Statement PDF',
                        icon: const Icon(Icons.picture_as_pdf_rounded,
                            color: kSkyDark),
                        onPressed: () async {
                          final bytes = await _buildPartyStatementPdf(
                            data: currentData,
                            party: party,
                          );
                          final safeName = party['name']
                              .toString()
                              .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_');
                          await Printing.sharePdf(
                            bytes: bytes,
                            filename:
                                'statement_${safeName}_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
                          );
                        },
                      ),
                      IconButton(
                        tooltip: 'WhatsApp',
                        icon: const Icon(Icons.chat_rounded,
                            color: Color(0xFF059669)),
                        onPressed: () => openWhatsAppDirect(
                          context: innerCtx,
                          phoneRaw: party['phone']?.toString() ?? '',
                          message: buildStylishWhatsAppReminder(
                            partyName: party['name'].toString(),
                            balance: bal,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                          ),
                          onPressed: busy
                              ? null
                              : () async {
                                  final updated = await _showAddPaymentDialog(
                                    innerCtx,
                                    currentData,
                                    widget.onSave,
                                    initialPartyId: partyId,
                                  );
                                  if (updated != null && innerCtx.mounted) {
                                    setLocal(() => currentData = updated);
                                  }
                                },
                          icon: const Icon(Icons.payments_rounded, size: 17),
                          label: const Text('Add Payment'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: busy
                              ? null
                              : () async {
                                  final updated =
                                      await _showAddCreditNoteDialog(
                                    innerCtx,
                                    currentData,
                                    widget.onSave,
                                    initialPartyId: partyId,
                                  );
                                  if (updated != null && innerCtx.mounted) {
                                    setLocal(() => currentData = updated);
                                  }
                                },
                          icon: const Icon(Icons.assignment_return_rounded,
                              size: 17),
                          label: const Text('Credit Note'),
                        ),
                      ),
                    ],
                  ),
                  if (bal < 0) ...[
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFFFBEB),
                        foregroundColor: const Color(0xFFB45309),
                        side: const BorderSide(color: Color(0xFFFDE68A)),
                      ),
                      onPressed: busy
                          ? null
                          : () async {
                              final updated = await _showRefundAdvanceDialog(
                                innerCtx,
                                currentData,
                                widget.onSave,
                                party: party,
                                advanceAmount: bal.abs(),
                              );
                              if (updated != null && innerCtx.mounted) {
                                setLocal(() => currentData = updated);
                              }
                            },
                      icon: const Icon(Icons.currency_rupee_rounded, size: 17),
                      label: Text(
                        'Refund / Clear Advance (${fmtINR(bal.abs())})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Expanded(
                    child: DefaultTabController(
                      length: 3,
                      child: Column(
                        children: [
                          TabBar(
                            labelColor: kSkyDark,
                            indicatorColor: kSkyPrimary,
                            tabs: [
                              Tab(text: 'Bills (${partyBills.length})'),
                              Tab(text: 'Payments (${partyPays.length})'),
                              Tab(text: 'Returns (${partyCns.length})'),
                            ],
                          ),
                          Expanded(
                            child: TabBarView(
                              children: [
                                partyBills.isEmpty
                                    ? const Center(child: Text('No bills yet.'))
                                    : ListView.builder(
                                        itemCount: partyBills.length,
                                        itemBuilder: (_, i) {
                                          final inv = partyBills[i];
                                          final cancelled =
                                              BusinessData.isCancelled(inv);
                                          return ListTile(
                                            dense: true,
                                            title: Text(
                                              '${inv['billNo']} · ${fmtINR((inv['grandTotal'] as num?) ?? 0)}',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                decoration: cancelled
                                                    ? TextDecoration.lineThrough
                                                    : null,
                                              ),
                                            ),
                                            subtitle: Text(
                                              '${inv['date']}${cancelled ? ' · CANCELLED' : ''}',
                                            ),
                                            trailing: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  icon: const Icon(
                                                      Icons.preview_rounded,
                                                      size: 19,
                                                      color: kSkyDark),
                                                  onPressed: () =>
                                                      openInvoicePreviewDialog(
                                                    innerCtx,
                                                    inv,
                                                  ),
                                                ),
                                                if (!cancelled &&
                                                    widget.onEditInvoice !=
                                                        null)
                                                  IconButton(
                                                    icon: const Icon(
                                                        Icons.edit_outlined,
                                                        size: 19,
                                                        color: kSkyPrimary),
                                                    onPressed: () async {
                                                      await Navigator.of(
                                                              sheetCtx)
                                                          .maybePop();
                                                      widget
                                                          .onEditInvoice!(inv);
                                                    },
                                                  ),
                                                if (cancelled &&
                                                    widget.onReopenInvoice !=
                                                        null)
                                                  IconButton(
                                                    icon: const Icon(
                                                        Icons.restore_rounded,
                                                        size: 19,
                                                        color:
                                                            Color(0xFF047857)),
                                                    onPressed: () async {
                                                      await Navigator.of(
                                                              sheetCtx)
                                                          .maybePop();
                                                      widget.onReopenInvoice!(
                                                          inv);
                                                    },
                                                  ),
                                                if (cancelled)
                                                  IconButton(
                                                    icon: const Icon(
                                                        Icons.delete_forever,
                                                        size: 19,
                                                        color:
                                                            Colors.redAccent),
                                                    onPressed: () async {
                                                      await Navigator.of(
                                                              sheetCtx)
                                                          .maybePop();
                                                      widget.onDeleteCancelled(
                                                          inv);
                                                    },
                                                  )
                                                else
                                                  IconButton(
                                                    icon: const Icon(
                                                        Icons.block_rounded,
                                                        size: 19,
                                                        color:
                                                            Colors.redAccent),
                                                    onPressed: () async {
                                                      await Navigator.of(
                                                              sheetCtx)
                                                          .maybePop();
                                                      widget.onCancelInvoice(
                                                        inv,
                                                        'Cancelled from folder',
                                                      );
                                                    },
                                                  ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                partyPays.isEmpty
                                    ? const Center(
                                        child: Text('No payments yet.'))
                                    : ListView.builder(
                                        itemCount: partyPays.length,
                                        itemBuilder: (_, i) {
                                          final p = partyPays[i];
                                          final amt =
                                              (p['amount'] as num?)?.toDouble() ??
                                                  0;
                                          final isRefund = amt < 0;
                                          return ListTile(
                                            dense: true,
                                            title: Text(
                                              isRefund
                                                  ? 'Refund: ${fmtINR(amt.abs())} (${p['mode'] ?? 'Cash'})'
                                                  : '${fmtINR(amt)} (${p['mode'] ?? 'Cash'})',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                color: isRefund
                                                    ? const Color(0xFFB45309)
                                                    : const Color(0xFF047857),
                                              ),
                                            ),
                                            subtitle: Text(
                                              '${p['date']}${(p['note']?.toString().isNotEmpty ?? false) ? ' · ${p['note']}' : ''}',
                                            ),
                                            trailing: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (!isRefund)
                                                  IconButton(
                                                    visualDensity:
                                                        VisualDensity.compact,
                                                    tooltip: 'Edit Payment',
                                                    icon: const Icon(
                                                      Icons.edit_outlined,
                                                      size: 18,
                                                      color: kSkyPrimary,
                                                    ),
                                                    onPressed: busy
                                                        ? null
                                                        : () async {
                                                            final updated =
                                                                await _showAddPaymentDialog(
                                                              innerCtx,
                                                              currentData,
                                                              widget.onSave,
                                                              initialPartyId:
                                                                  partyId,
                                                              existing: p,
                                                            );
                                                            if (updated !=
                                                                    null &&
                                                                innerCtx
                                                                    .mounted) {
                                                              setLocal(() =>
                                                                  currentData =
                                                                      updated);
                                                            }
                                                          },
                                                  ),
                                                IconButton(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  tooltip: 'Delete Entry',
                                                  icon: const Icon(
                                                    Icons.delete_outline,
                                                    size: 19,
                                                    color: Colors.redAccent,
                                                  ),
                                                  onPressed: busy
                                                      ? null
                                                      : () async {
                                                          final ok =
                                                              await showGlassDialog<
                                                                  bool>(
                                                            context: innerCtx,
                                                            builder:
                                                                (dialogCtx) =>
                                                                    AlertDialog(
                                                              title: Text(isRefund
                                                                  ? 'Delete Refund Entry?'
                                                                  : 'Delete Payment Entry?'),
                                                              content: Text(
                                                                'Remove ${fmtINR(amt.abs())} (${p['mode'] ?? 'Cash'}) on ${p['date']}?',
                                                              ),
                                                              actions: [
                                                                TextButton(
                                                                  onPressed: () =>
                                                                      Navigator.of(
                                                                              dialogCtx)
                                                                          .pop(
                                                                              false),
                                                                  child:
                                                                      const Text(
                                                                          'Cancel'),
                                                                ),
                                                                FilledButton(
                                                                  style: FilledButton
                                                                      .styleFrom(
                                                                    backgroundColor:
                                                                        Colors
                                                                            .redAccent,
                                                                  ),
                                                                  onPressed: () =>
                                                                      Navigator.of(
                                                                              dialogCtx)
                                                                          .pop(
                                                                              true),
                                                                  child:
                                                                      const Text(
                                                                          'Delete'),
                                                                ),
                                                              ],
                                                            ),
                                                          );
                                                          if (ok != true ||
                                                              !innerCtx
                                                                  .mounted) {
                                                            return;
                                                          }
                                                          setLocal(
                                                              () => busy = true);
                                                          final nextPays =
                                                              currentData
                                                                  .payments
                                                                  .where((e) =>
                                                                      e['id'] !=
                                                                      p['id'])
                                                                  .toList();
                                                          final nextData =
                                                              currentData
                                                                  .copyWith(
                                                            payments: nextPays,
                                                          );
                                                          await widget.onSave(
                                                              nextData);
                                                          CounterFeedback
                                                              .tapLight();
                                                          if (innerCtx
                                                              .mounted) {
                                                            setLocal(() {
                                                              currentData =
                                                                  nextData;
                                                              busy = false;
                                                            });
                                                          }
                                                        },
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                partyCns.isEmpty
                                    ? const Center(
                                        child: Text('No credit notes yet.'))
                                    : ListView.builder(
                                        itemCount: partyCns.length,
                                        itemBuilder: (_, i) {
                                          final c = partyCns[i];
                                          final amt =
                                              (c['amount'] as num?)?.toDouble() ??
                                                  0;
                                          return ListTile(
                                            dense: true,
                                            title: Text(
                                              fmtINR(amt),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                color: kSkyDark,
                                              ),
                                            ),
                                            subtitle: Text(
                                              '${c['date']} · ${c['reason'] ?? ''}',
                                            ),
                                            trailing: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  tooltip: 'Edit Credit Note',
                                                  icon: const Icon(
                                                    Icons.edit_outlined,
                                                    size: 18,
                                                    color: kSkyPrimary,
                                                  ),
                                                  onPressed: busy
                                                      ? null
                                                      : () async {
                                                          final updated =
                                                              await _showAddCreditNoteDialog(
                                                            innerCtx,
                                                            currentData,
                                                            widget.onSave,
                                                            initialPartyId:
                                                                partyId,
                                                            existing: c,
                                                          );
                                                          if (updated != null &&
                                                              innerCtx
                                                                  .mounted) {
                                                            setLocal(() =>
                                                                currentData =
                                                                    updated);
                                                          }
                                                        },
                                                ),
                                                IconButton(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  tooltip: 'Delete Credit Note',
                                                  icon: const Icon(
                                                    Icons.delete_outline,
                                                    size: 19,
                                                    color: Colors.redAccent,
                                                  ),
                                                  onPressed: busy
                                                      ? null
                                                      : () async {
                                                          final ok =
                                                              await showGlassDialog<
                                                                  bool>(
                                                            context: innerCtx,
                                                            builder:
                                                                (dialogCtx) =>
                                                                    AlertDialog(
                                                              title: const Text(
                                                                  'Delete Credit Note?'),
                                                              content: Text(
                                                                'Remove ${fmtINR(amt)} (${c['reason'] ?? 'Return'}) on ${c['date']}?',
                                                              ),
                                                              actions: [
                                                                TextButton(
                                                                  onPressed: () =>
                                                                      Navigator.of(
                                                                              dialogCtx)
                                                                          .pop(
                                                                              false),
                                                                  child:
                                                                      const Text(
                                                                          'Cancel'),
                                                                ),
                                                                FilledButton(
                                                                  style: FilledButton
                                                                      .styleFrom(
                                                                    backgroundColor:
                                                                        Colors
                                                                            .redAccent,
                                                                  ),
                                                                  onPressed: () =>
                                                                      Navigator.of(
                                                                              dialogCtx)
                                                                          .pop(
                                                                              true),
                                                                  child:
                                                                      const Text(
                                                                          'Delete'),
                                                                ),
                                                              ],
                                                            ),
                                                          );
                                                          if (ok != true ||
                                                              !innerCtx
                                                                  .mounted) {
                                                            return;
                                                          }
                                                          setLocal(
                                                              () => busy = true);
                                                          final nextCns =
                                                              currentData
                                                                  .creditNotes
                                                                  .where((e) =>
                                                                      e['id'] !=
                                                                      c['id'])
                                                                  .toList();
                                                          final nextData =
                                                              currentData
                                                                  .copyWith(
                                                            creditNotes:
                                                                nextCns,
                                                          );
                                                          await widget.onSave(
                                                              nextData);
                                                          CounterFeedback
                                                              .tapLight();
                                                          if (innerCtx
                                                              .mounted) {
                                                            setLocal(() {
                                                              currentData =
                                                                  nextData;
                                                              busy = false;
                                                            });
                                                          }
                                                        },
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

Future<BusinessData?> _showRefundAdvanceDialog(
  BuildContext context,
  BusinessData data,
  Future<void> Function(BusinessData) onSave, {
  required JsonMap party,
  required double advanceAmount,
}) async {
  String mode = 'Cash';
  DateTime selectedDate = todayDateOnly();
  final amtCtrl = TextEditingController(
    text: advanceAmount == advanceAmount.roundToDouble()
        ? advanceAmount.toStringAsFixed(0)
        : advanceAmount.toStringAsFixed(2),
  );
  final noteCtrl = TextEditingController(text: 'Advance Refunded');

  final ok = await showGlassDialog<bool>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: const Text('Refund / Clear Advance'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Party: ${party['name']}\nCurrent Advance: ${fmtINR(advanceAmount)}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF047857),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amtCtrl,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration:
                    const InputDecoration(labelText: 'Refund Amount (₹)'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: mode,
                decoration: const InputDecoration(labelText: 'Refund Mode'),
                items: const ['Cash', 'UPI', 'Bank Transfer', 'Adjustment']
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) => setLocal(() => mode = v ?? 'Cash'),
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
                    initialDate:
                        selectedDate.isAfter(today) ? today : selectedDate,
                    firstDate: DateTime(2024, 1, 1),
                    lastDate: today,
                  );
                  if (picked != null && !isFutureDate(picked)) {
                    setLocal(() => selectedDate = picked);
                  }
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Note'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB45309),
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Confirm Refund'),
          ),
        ],
      ),
    ),
  );

  final refundAmt = _round2(double.tryParse(amtCtrl.text.trim()) ?? 0);
  if (ok != true || refundAmt <= 0) return null;

  final nowMs = DateTime.now().millisecondsSinceEpoch;
  final JsonMap entry = {
    'id': 'ref_$nowMs',
    'createdAtMs': nowMs,
    'updatedAtMs': nowMs,
    'type': 'refund',
    'partyId': party['id'].toString(),
    'partyName': party['name'].toString(),
    'amount': -refundAmt,
    'mode': mode,
    'date': DateFormat('yyyy-MM-dd').format(selectedDate),
    'note': noteCtrl.text.trim(),
  };

  final nextData = data.copyWith(payments: [entry, ...data.payments]);
  CounterFeedback.billSaved();
  await onSave(nextData);
  return nextData;
}

Future<BusinessData?> _showAddPaymentDialog(
  BuildContext context,
  BusinessData data,
  Future<void> Function(BusinessData) onSave, {
  String? initialPartyId,
  JsonMap? existing,
}) async {
  if (data.parties.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Add a party first in Folders tab.')),
    );
    return null;
  }
  String partyId = existing?['partyId']?.toString() ??
      initialPartyId ??
      data.parties.first['id'].toString();
  String mode = existing?['mode']?.toString() ?? 'Cash';
  const modes = ['Cash', 'UPI', 'Bank Transfer', 'Cheque'];
  if (!modes.contains(mode)) mode = 'Cash';

  DateTime selectedDate =
      DateTime.tryParse(existing?['date']?.toString() ?? '') ?? todayDateOnly();
  final existingAmt = (existing?['amount'] as num?)?.toDouble() ?? 0;
  final amtCtrl = TextEditingController(
    text: existing == null ? '' : existingAmt.toString(),
  );
  final noteCtrl =
      TextEditingController(text: existing?['note']?.toString() ?? '');

  final ok = await showGlassDialog<bool>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        final curBal = data.partyBalance(partyId);
        final effectiveDue =
            existing == null ? curBal : _round2(curBal + existingAmt);

        return AlertDialog(
          title: Text(existing == null ? 'Receive Payment' : 'Edit Payment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  value: data.parties.any((p) => p['id'].toString() == partyId)
                      ? partyId
                      : data.parties.first['id'].toString(),
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Party'),
                  items: data.parties
                      .map((p) => DropdownMenuItem(
                            value: p['id'].toString(),
                            child: Text(
                              p['name'].toString(),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: existing != null
                      ? null
                      : (v) => setLocal(() => partyId = v ?? partyId),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      effectiveDue > 0
                          ? 'Due: ${fmtINR(effectiveDue)}'
                          : (effectiveDue < 0
                              ? 'Advance: ${fmtINR(effectiveDue.abs())}'
                              : 'Settled (₹0)'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: effectiveDue > 0
                            ? const Color(0xFFB45309)
                            : const Color(0xFF047857),
                      ),
                    ),
                    if (effectiveDue > 0)
                      TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        onPressed: () {
                          amtCtrl.text =
                              effectiveDue == effectiveDue.roundToDouble()
                                  ? effectiveDue.toStringAsFixed(0)
                                  : effectiveDue.toStringAsFixed(2);
                        },
                        child: const Text('Fill Full Due',
                            style: TextStyle(fontSize: 11.5)),
                      ),
                  ],
                ),
                TextField(
                  controller: amtCtrl,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Amount (₹)'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: mode,
                  decoration: const InputDecoration(labelText: 'Payment Mode'),
                  items: modes
                      .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) => setLocal(() => mode = v ?? 'Cash'),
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
                      initialDate:
                          selectedDate.isAfter(today) ? today : selectedDate,
                      firstDate: DateTime(2024, 1, 1),
                      lastDate: today,
                    );
                    if (picked != null && !isFutureDate(picked)) {
                      setLocal(() => selectedDate = picked);
                    }
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: noteCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Note / UTR (Optional)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: Text(existing == null ? 'Save Payment' : 'Update'),
            ),
          ],
        );
      },
    ),
  );
  final amount = _round2(double.tryParse(amtCtrl.text.trim()) ?? 0);
  if (ok != true || amount <= 0) return null;

  final curBal = data.partyBalance(partyId);
  final effectiveDue =
      existing == null ? curBal : _round2(curBal + existingAmt);
  final extraAdvance = _round2(amount - effectiveDue);

  if (extraAdvance > 0 && context.mounted) {
    CounterFeedback.warningMedium();
    final confirmAdv = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Advance Warning!'),
        content: Text(
          'Entered amount (${fmtINR(amount)}) exceeds pending due (${fmtINR(effectiveDue > 0 ? effectiveDue : 0)}).\n\n${fmtINR(extraAdvance)} will be saved as Advance / Credit. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Save Anyway'),
          ),
        ],
      ),
    );
    if (confirmAdv != true) return null;
  }

  final party = data.parties.firstWhere(
    (p) => p['id'].toString() == partyId,
    orElse: () => const {'name': 'Party'},
  );
  final nowMs = DateTime.now().millisecondsSinceEpoch;
  final JsonMap entry = {
    'id': existing?['id'] ?? 'pay_$nowMs',
    'createdAtMs': existing?['createdAtMs'] ?? nowMs,
    'updatedAtMs': nowMs,
    'partyId': partyId,
    'partyName': party['name'].toString(),
    'amount': amount,
    'mode': mode,
    'date': DateFormat('yyyy-MM-dd').format(selectedDate),
    'note': noteCtrl.text.trim(),
  };

  final nextPays = existing == null
      ? [entry, ...data.payments]
      : data.payments
          .map((e) => e['id'] == existing['id'] ? entry : e)
          .toList();
  final nextData = data.copyWith(payments: nextPays);

  CounterFeedback.billSaved();
  await onSave(nextData);
  return nextData;
}

Future<BusinessData?> _showAddCreditNoteDialog(
  BuildContext context,
  BusinessData data,
  Future<void> Function(BusinessData) onSave, {
  String? initialPartyId,
  JsonMap? existing,
}) async {
  if (data.parties.isEmpty) return null;
  String partyId = existing?['partyId']?.toString() ??
      initialPartyId ??
      data.parties.first['id'].toString();
  DateTime selectedDate =
      DateTime.tryParse(existing?['date']?.toString() ?? '') ?? todayDateOnly();
  final existingAmt = (existing?['amount'] as num?)?.toDouble() ?? 0;
  final amtCtrl = TextEditingController(
    text: existing == null ? '' : existingAmt.toString(),
  );
  final reasonCtrl = TextEditingController(
    text: existing?['reason']?.toString() ?? 'Goods Return / Rate Diff',
  );

  final ok = await showGlassDialog<bool>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        final curBal = data.partyBalance(partyId);
        final effectiveDue =
            existing == null ? curBal : _round2(curBal + existingAmt);

        return AlertDialog(
          title: Text(existing == null
              ? 'Add Credit Note / Return'
              : 'Edit Credit Note'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  value: data.parties.any((p) => p['id'].toString() == partyId)
                      ? partyId
                      : data.parties.first['id'].toString(),
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Party'),
                  items: data.parties
                      .map((p) => DropdownMenuItem(
                            value: p['id'].toString(),
                            child: Text(
                              p['name'].toString(),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: existing != null
                      ? null
                      : (v) => setLocal(() => partyId = v ?? partyId),
                ),
                const SizedBox(height: 6),
                Text(
                  effectiveDue > 0
                      ? 'Current Due: ${fmtINR(effectiveDue)}'
                      : (effectiveDue < 0
                          ? 'Current Advance: ${fmtINR(effectiveDue.abs())}'
                          : 'Settled (₹0)'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: effectiveDue > 0
                        ? const Color(0xFFB45309)
                        : const Color(0xFF047857),
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: amtCtrl,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration:
                      const InputDecoration(labelText: 'Credit Amount (₹)'),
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
                      initialDate:
                          selectedDate.isAfter(today) ? today : selectedDate,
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
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: Text(existing == null ? 'Save Credit Note' : 'Update'),
            ),
          ],
        );
      },
    ),
  );
  final amount = _round2(double.tryParse(amtCtrl.text.trim()) ?? 0);
  if (ok != true || amount <= 0) return null;

  final curBal = data.partyBalance(partyId);
  final effectiveDue =
      existing == null ? curBal : _round2(curBal + existingAmt);
  final extraAdvance = _round2(amount - effectiveDue);

  if (extraAdvance > 0 && context.mounted) {
    CounterFeedback.warningMedium();
    final confirmAdv = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Advance Warning!'),
        content: Text(
          'Credit note (${fmtINR(amount)}) exceeds pending due (${fmtINR(effectiveDue > 0 ? effectiveDue : 0)}).\n\n${fmtINR(extraAdvance)} will show as Advance / Credit. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Save Anyway'),
          ),
        ],
      ),
    );
    if (confirmAdv != true) return null;
  }

  final party = data.parties.firstWhere(
    (p) => p['id'].toString() == partyId,
    orElse: () => const {'name': 'Party'},
  );
  final nowMs = DateTime.now().millisecondsSinceEpoch;
  final JsonMap entry = {
    'id': existing?['id'] ?? 'cn_$nowMs',
    'createdAtMs': existing?['createdAtMs'] ?? nowMs,
    'updatedAtMs': nowMs,
    'partyId': partyId,
    'partyName': party['name'].toString(),
    'amount': amount,
    'reason': reasonCtrl.text.trim(),
    'date': DateFormat('yyyy-MM-dd').format(selectedDate),
  };

  final nextCns = existing == null
      ? [entry, ...data.creditNotes]
      : data.creditNotes
          .map((e) => e['id'] == existing['id'] ? entry : e)
          .toList();
  final nextData = data.copyWith(creditNotes: nextCns);

  CounterFeedback.billSaved();
  await onSave(nextData);
  return nextData;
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
  String _view = 'Due';

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final buckets = d.agingBuckets();
    final q = _query.trim().toLowerCase();

    final dueParties = d.parties.where((p) {
      final bal = d.partyBalance(p['id'].toString());
      if (_view == 'Due' && bal <= 0) return false;
      if (_view == 'Advance' && bal >= 0) return false;
      if (q.isEmpty) return true;
      return (p['name']?.toString().toLowerCase() ?? '').contains(q) ||
          (p['phone']?.toString().toLowerCase() ?? '').contains(q);
    }).toList()
      ..sort((a, b) => d
          .partyBalance(b['id'].toString())
          .compareTo(d.partyBalance(a['id'].toString())));

    final filteredPayments = d.payments.where((p) {
      if (q.isEmpty) return true;
      return (p['partyName']?.toString().toLowerCase() ?? '').contains(q) ||
          (p['mode']?.toString().toLowerCase() ?? '').contains(q) ||
          (p['note']?.toString().toLowerCase() ?? '').contains(q);
    }).toList();

    final filteredCredits = d.creditNotes.where((c) {
      if (q.isEmpty) return true;
      return (c['partyName']?.toString().toLowerCase() ?? '').contains(q) ||
          (c['reason']?.toString().toLowerCase() ?? '').contains(q);
    }).toList();

    final isPartyList = _view == 'Due' || _view == 'Advance';
    final itemCount = isPartyList
        ? dueParties.length
        : (_view == 'History'
            ? filteredPayments.length
            : filteredCredits.length);

    return CustomScrollView(
      cacheExtent: 900,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GlassCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Receivables Aging',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: kInkDark,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => _editTargetsDialog(context, d),
                            icon: const Icon(Icons.flag_rounded, size: 16),
                            label: const Text('Targets',
                                style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          _agingChip('0–21d', buckets['0-21'] ?? 0, kSkyDark),
                          const SizedBox(width: 6),
                          _agingChip('22–45d', buckets['22-45'] ?? 0,
                              const Color(0xFFB45309)),
                          const SizedBox(width: 6),
                          _agingChip(
                              '45+d', buckets['45+'] ?? 0, Colors.redAccent),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                        ),
                        onPressed: () =>
                            _showAddPaymentDialog(context, d, widget.onSave),
                        icon: const Icon(Icons.add_card_rounded, size: 18),
                        label: const Text('Add Payment'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _showAddCreditNoteDialog(context, d, widget.onSave),
                        icon: const Icon(Icons.assignment_return_rounded,
                            size: 18),
                        label: const Text('Credit Note'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search Party, Mode or Note',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final v in const [
                        ('Due', 'Pending Due'),
                        ('Advance', 'Advance / Credit'),
                        ('History', 'Payment History'),
                        ('Credits', 'Credit Notes'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            selectedColor: kSkyTint,
                            label: Text(v.$2,
                                style: const TextStyle(fontSize: 12)),
                            selected: _view == v.$1,
                            onSelected: (_) => setState(() => _view = v.$1),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (itemCount == 0)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: GlassEmptyState(
              icon: Icons.payments_rounded,
              title: 'No Records Found',
              subtitle: 'Payments and pending balances will appear here.',
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 125),
            sliver: SliverList.builder(
              itemCount: itemCount,
              itemBuilder: (_, i) {
                if (isPartyList) {
                  final p = dueParties[i];
                  final id = p['id'].toString();
                  final bal = d.partyBalance(id);
                  final isAdvance = bal < 0;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: GlassCard(
                      radius: 18,
                      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p['name'].toString(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: kInkDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isAdvance
                                      ? 'Advance / Credit: ${fmtINR(bal.abs())}'
                                      : 'Pending Due: ${fmtINR(bal)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: isAdvance
                                        ? const Color(0xFF047857)
                                        : const Color(0xFFB45309),
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isAdvance)
                            IconButton(
                              tooltip: 'Refund Advance',
                              icon: const Icon(Icons.currency_rupee_rounded,
                                  color: Color(0xFFB45309)),
                              onPressed: () => _showRefundAdvanceDialog(
                                context,
                                d,
                                widget.onSave,
                                party: p,
                                advanceAmount: bal.abs(),
                              ),
                            )
                          else
                            IconButton(
                              tooltip: 'Receive Payment',
                              icon: const Icon(Icons.add_circle_rounded,
                                  color: Color(0xFF059669)),
                              onPressed: () => _showAddPaymentDialog(
                                context,
                                d,
                                widget.onSave,
                                initialPartyId: id,
                              ),
                            ),
                          IconButton(
                            tooltip: 'WhatsApp Reminder',
                            icon: const Icon(Icons.chat_rounded,
                                color: kSkyDark),
                            onPressed: () => openWhatsAppDirect(
                              context: context,
                              phoneRaw: p['phone']?.toString() ?? '',
                              message: buildStylishWhatsAppReminder(
                                partyName: p['name'].toString(),
                                balance: bal,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                if (_view == 'History') {
                  final pay = filteredPayments[i];
                  final amt = (pay['amount'] as num?)?.toDouble() ?? 0;
                  final isRefund = amt < 0;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: GlassCard(
                      radius: 16,
                      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isRefund
                                      ? '${pay['partyName']} · Refund ${fmtINR(amt.abs())}'
                                      : '${pay['partyName']} · ${fmtINR(amt)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: isRefund
                                        ? const Color(0xFFB45309)
                                        : const Color(0xFF047857),
                                  ),
                                ),
                                Text(
                                  '${pay['date']} · ${pay['mode'] ?? 'Cash'}${(pay['note']?.toString().isNotEmpty ?? false) ? ' · ${pay['note']}' : ''}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: kInkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!isRefund)
                            IconButton(
                              tooltip: 'Edit Payment',
                              icon: const Icon(Icons.edit_outlined,
                                  size: 19, color: kSkyPrimary),
                              onPressed: () => _showAddPaymentDialog(
                                context,
                                d,
                                widget.onSave,
                                initialPartyId: pay['partyId']?.toString(),
                                existing: pay,
                              ),
                            ),
                          IconButton(
                            tooltip: 'Delete Entry',
                            icon: const Icon(Icons.delete_outline,
                                size: 20, color: Colors.redAccent),
                            onPressed: () async {
                              final ok = await showGlassDialog<bool>(
                                context: context,
                                builder: (dialogCtx) => AlertDialog(
                                  title: Text(isRefund
                                      ? 'Delete Refund Entry?'
                                      : 'Delete Payment Entry?'),
                                  content: Text(
                                    'Remove ${fmtINR(amt.abs())} entry for ${pay['partyName']}?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(dialogCtx).pop(false),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: Colors.redAccent,
                                      ),
                                      onPressed: () =>
                                          Navigator.of(dialogCtx).pop(true),
                                      child: const Text('Delete'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok != true) return;
                              final next = d.payments
                                  .where((e) => e['id'] != pay['id'])
                                  .toList();
                              await widget.onSave(d.copyWith(payments: next));
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final cn = filteredCredits[i];
                final cnAmt = (cn['amount'] as num?)?.toDouble() ?? 0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: GlassCard(
                    radius: 16,
                    padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${cn['partyName']} · ${fmtINR(cnAmt)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: kSkyDark,
                                ),
                              ),
                              Text(
                                '${cn['date']} · ${cn['reason'] ?? ''}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: kInkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit Credit Note',
                          icon: const Icon(Icons.edit_outlined,
                              size: 19, color: kSkyPrimary),
                          onPressed: () => _showAddCreditNoteDialog(
                            context,
                            d,
                            widget.onSave,
                            initialPartyId: cn['partyId']?.toString(),
                            existing: cn,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete Credit Note',
                          icon: const Icon(Icons.delete_outline,
                              size: 20, color: Colors.redAccent),
                          onPressed: () async {
                            final ok = await showGlassDialog<bool>(
                              context: context,
                              builder: (dialogCtx) => AlertDialog(
                                title: const Text('Delete Credit Note?'),
                                content: Text(
                                  'Remove ${fmtINR(cnAmt)} credit note for ${cn['partyName']}?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(dialogCtx).pop(false),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.redAccent,
                                    ),
                                    onPressed: () =>
                                        Navigator.of(dialogCtx).pop(true),
                                    child: const Text('Delete'),
                                  ),
                                ],
                              ),
                            );
                            if (ok != true) return;
                            final next = d.creditNotes
                                .where((e) => e['id'] != cn['id'])
                                .toList();
                            await widget.onSave(d.copyWith(creditNotes: next));
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _agingChip(String label, double val, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.85),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kSkyBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(fontSize: 10.5, color: kInkMuted)),
            const SizedBox(height: 2),
            Text(
              fmtINR(val),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editTargetsDialog(BuildContext context, BusinessData d) async {
    final mKey = d.currentMonthKey;
    final salesCtrl = TextEditingController(
      text: d.salesTargetForMonth(mKey).toStringAsFixed(0),
    );
    final colCtrl = TextEditingController(
      text: d.collectionTargetForMonth(mKey).toStringAsFixed(0),
    );

    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Monthly Targets ($mKey)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: salesCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Sales Target (₹)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: colCtrl,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Collection Target (₹)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final nextTargets = Map<String, JsonMap>.from(d.monthlyTargets);
    nextTargets[mKey] = {
      'salesTarget': double.tryParse(salesCtrl.text.trim()) ?? 500000,
      'collectionTarget': double.tryParse(colCtrl.text.trim()) ?? 450000,
    };
    await widget.onSave(d.copyWith(monthlyTargets: nextTargets));
  }
}
