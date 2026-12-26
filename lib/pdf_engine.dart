import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'core.dart';
import 'models.dart';

List<List<JsonMap>> _chunkItemsSmart(List<JsonMap> items, int baseChunkSize) {
  final hasLongNames = items.any((e) =>
      ('${e['name'] ?? ''} ${e['hsn'] ?? ''} ${e['note'] ?? ''}').length > 34);
  final effectiveSize =
      hasLongNames ? math.max(10, baseChunkSize - 3) : baseChunkSize;
  final out = <List<JsonMap>>[];
  for (int i = 0; i < items.length; i += effectiveSize) {
    out.add(items.sublist(i, math.min(i + effectiveSize, items.length)));
  }
  return out.isEmpty ? [<JsonMap>[]] : out;
}

pw.Widget _invoiceSlip(
  JsonMap inv,
  List<JsonMap> slipItems, {
  required int startIndex,
  required int pageNo,
  required int totalPages,
  required bool showTotals,
  required String copyTag,
  required bool compact,
}) {
  final prevDue = (inv['previousBalance'] as num?)?.toDouble() ?? 0;
  final discount = (inv['discount'] as num?)?.toDouble() ?? 0;
  final transport = (inv['transport'] as num?)?.toDouble() ?? 0;
  final roundOff = (inv['roundOff'] as num?)?.toDouble() ?? 0;
  final billTotal = (inv['grandTotal'] as num?)?.toDouble() ?? 0;
  final netPayable =
      (inv['netPayable'] as num?)?.toDouble() ?? (billTotal + prevDue);

  final rawDate = inv['date']?.toString() ?? '';
  final parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
  final dueDate = parsedDate.add(const Duration(days: 21));
  final displayDate = DateFormat('dd-MM-yyyy').format(parsedDate);
  final displayDueDate = DateFormat('dd-MM-yyyy').format(dueDate);
  final topDate = DateFormat('dd MMM yyyy').format(parsedDate);
  final billNo = inv['billNo']?.toString() ?? 'SPT-0001';
  final cancelled = BusinessData.isCancelled(inv);
  final isEstimate =
      inv['docType'] == 'estimate' || inv['status'] == 'quotation';

  final double titleSize = compact ? 14 : 24;
  final double pad = compact ? 6 : 14;
  final double cellPad = compact ? 1.6 : 4.5;

  return pw.Container(
    padding: pw.EdgeInsets.all(pad),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: PdfColors.grey500, width: 0.7),
    ),
    child: pw.Stack(
      children: [
        if (isEstimate)
          pw.Positioned.fill(
            child: pw.Center(
              child: pw.Transform.rotate(
                angle: -0.35,
                child: pw.Text(
                  'ESTIMATE / ROUGH BILL',
                  style: pw.TextStyle(
                    fontSize: compact ? 22 : 42,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey200,
                  ),
                ),
              ),
            ),
          ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      cancelled
                          ? 'INVOICE (CANCELLED)'
                          : (isEstimate
                              ? 'ESTIMATE / QUOTATION'
                              : 'TAX-FREE INVOICE'),
                      style: pw.TextStyle(
                          fontSize: titleSize, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Text(
                      pageNo > 1
                          ? '$copyTag  |  Continued Page $pageNo/$totalPages'
                          : '$copyTag  |  Page $pageNo/$totalPages',
                      style: pw.TextStyle(
                          fontSize: compact ? 7.0 : 9,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey700),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(topDate,
                        style: pw.TextStyle(fontSize: compact ? 7.6 : 10)),
                    pw.Text('Invoice No. $billNo',
                        style: pw.TextStyle(
                            fontSize: compact ? 7.6 : 10,
                            fontStyle: pw.FontStyle.italic)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: compact ? 3 : 8),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(kFirmName,
                          style: pw.TextStyle(
                              fontSize: compact ? 7.8 : 10.5,
                              fontWeight: pw.FontWeight.bold)),
                      pw.Text('$kFirmAddress | $kFirmPhones',
                          style: pw.TextStyle(fontSize: compact ? 6.8 : 8.8)),
                    ],
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('Bill To: ${inv['partyName'] ?? ''}',
                          style: pw.TextStyle(
                              fontSize: compact ? 7.8 : 10,
                              fontWeight: pw.FontWeight.bold)),
                      pw.Text(
                          'Date: $displayDate | Due: $displayDueDate${(inv['biltyNo']?.toString() ?? '').isNotEmpty ? ' | LR: ${inv['biltyNo']}' : ''}',
                          style: pw.TextStyle(fontSize: compact ? 6.8 : 8.8)),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: compact ? 3 : 5),
            pw.Container(
              padding: pw.EdgeInsets.symmetric(vertical: cellPad),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  top: pw.BorderSide(color: PdfColors.black, width: 0.8),
                  bottom: pw.BorderSide(color: PdfColors.black, width: 0.8),
                ),
              ),
              child: pw.Row(
                children: [
                  pw.Expanded(
                      flex: 5,
                      child: pw.Text('DESCRIPTION',
                          style: pw.TextStyle(
                              fontSize: compact ? 7.0 : 9,
                              fontWeight: pw.FontWeight.bold))),
                  pw.Expanded(
                      flex: 2,
                      child: pw.Text('QTY',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                              fontSize: compact ? 7.0 : 9,
                              fontWeight: pw.FontWeight.bold))),
                  pw.Expanded(
                      flex: 2,
                      child: pw.Text('RATE',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                              fontSize: compact ? 7.0 : 9,
                              fontWeight: pw.FontWeight.bold))),
                  pw.Expanded(
                      flex: 2,
                      child: pw.Text('AMOUNT',
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(
                              fontSize: compact ? 7.0 : 9,
                              fontWeight: pw.FontWeight.bold))),
                ],
              ),
            ),
            ...slipItems.asMap().entries.map((entry) {
              final idx = startIndex + entry.key + 1;
              final e = entry.value;
              final hsn =
                  (e['hsn']?.toString() ?? '').isEmpty ? '' : ' [${e['hsn']}]';
              final note = (e['note']?.toString() ?? '').isEmpty
                  ? ''
                  : ' (${e['note']})';
              return pw.Padding(
                padding: pw.EdgeInsets.symmetric(vertical: cellPad),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                        flex: 5,
                        child: pw.Text('$idx. ${e['name'] ?? ''}$hsn$note',
                            maxLines: 1,
                            style:
                                pw.TextStyle(fontSize: compact ? 7.0 : 9.0))),
                    pw.Expanded(
                        flex: 2,
                        child: pw.Text('${e['qty']}',
                            textAlign: pw.TextAlign.center,
                            style:
                                pw.TextStyle(fontSize: compact ? 7.0 : 9.0))),
                    pw.Expanded(
                        flex: 2,
                        child: pw.Text(fmtPdfRs((e['rate'] as num?) ?? 0),
                            textAlign: pw.TextAlign.center,
                            style:
                                pw.TextStyle(fontSize: compact ? 7.0 : 9.0))),
                    pw.Expanded(
                        flex: 2,
                        child: pw.Text(fmtPdfRs((e['amount'] as num?) ?? 0),
                            textAlign: pw.TextAlign.right,
                            style:
                                pw.TextStyle(fontSize: compact ? 7.0 : 9.0))),
                  ],
                ),
              );
            }),
            if (showTotals) ...[
              pw.Divider(color: PdfColors.black, thickness: 0.8),
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Container(
                    width: compact ? 130 : 170,
                    padding: const pw.EdgeInsets.all(4),
                    decoration: pw.BoxDecoration(
                      border:
                          pw.Border.all(color: PdfColors.grey400, width: 0.5),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('For $kFirmName',
                            style: pw.TextStyle(
                                fontSize: compact ? 6.5 : 8,
                                fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: compact ? 14 : 24),
                        pw.Text('Authorised Sign & Stamp',
                            style: pw.TextStyle(
                                fontSize: compact ? 6.0 : 7.5,
                                color: PdfColors.grey700)),
                      ],
                    ),
                  ),
                  pw.SizedBox(
                    width: compact ? 175 : 225,
                    child: pw.Column(
                      children: [
                        if (discount > 0)
                          pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('DISCOUNT',
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                              pw.Text('-${fmtPdfRs(discount)}',
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                            ],
                          ),
                        if (transport > 0)
                          pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('TRANSPORT',
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                              pw.Text(fmtPdfRs(transport),
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                            ],
                          ),
                        if (roundOff != 0)
                          pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('ROUND OFF',
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                              pw.Text(fmtPdfRs(roundOff),
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                            ],
                          ),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text('BILL TOTAL',
                                style: pw.TextStyle(
                                    fontSize: compact ? 7.6 : 10,
                                    fontWeight: pw.FontWeight.bold)),
                            pw.Text(fmtPdfRs(billTotal),
                                style: pw.TextStyle(
                                    fontSize: compact ? 7.6 : 10,
                                    fontWeight: pw.FontWeight.bold)),
                          ],
                        ),
                        if (prevDue > 0) ...[
                          pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('PREVIOUS DUE',
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                              pw.Text(fmtPdfRs(prevDue),
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                            ],
                          ),
                          pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('NET PAYABLE',
                                  style: pw.TextStyle(
                                      fontSize: compact ? 8.0 : 10.5,
                                      fontWeight: pw.FontWeight.bold)),
                              pw.Text(fmtPdfRs(netPayable),
                                  style: pw.TextStyle(
                                      fontSize: compact ? 8.0 : 10.5,
                                      fontWeight: pw.FontWeight.bold)),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ] else
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text('Continued on next page...',
                    style: pw.TextStyle(
                        fontSize: compact ? 7.0 : 8.5,
                        fontStyle: pw.FontStyle.italic,
                        color: PdfColors.grey700)),
              ),
          ],
        ),
      ],
    ),
  );
}

Future<Uint8List> buildInvoicePdfBytes(
  JsonMap inv, {
  PrintFormat format = PrintFormat.a4Duplicate,
}) async {
  final doc = pw.Document();
  final allItems = ((inv['items'] as List?) ?? const [])
      .map((e) => JsonMap.from(e as Map))
      .toList();

  if (format == PrintFormat.a4Duplicate) {
    final chunks = _chunkItemsSmart(allItems, 16);
    int startIdx = 0;
    for (int i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      final currentStart = startIdx;
      final isLast = i == chunks.length - 1;
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(12),
          build: (_) => pw.Column(
            children: [
              pw.Expanded(
                child: _invoiceSlip(
                  inv,
                  chunk,
                  startIndex: currentStart,
                  pageNo: i + 1,
                  totalPages: chunks.length,
                  showTotals: isLast,
                  copyTag: 'ORIGINAL FOR OFFICE (A5)',
                  compact: true,
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 4),
                child: pw.Text(
                  '- - - - - - - - - - - - - - - CUT HERE (2× A5 ON A4) - - - - - - - - - - - - - - -',
                  style: const pw.TextStyle(
                      fontSize: 7.2, color: PdfColors.grey600),
                ),
              ),
              pw.Expanded(
                child: _invoiceSlip(
                  inv,
                  chunk,
                  startIndex: currentStart,
                  pageNo: i + 1,
                  totalPages: chunks.length,
                  showTotals: isLast,
                  copyTag: 'DUPLICATE FOR PARTY (A5)',
                  compact: true,
                ),
              ),
            ],
          ),
        ),
      );
      startIdx += chunk.length;
    }
  } else {
    final compact = format == PrintFormat.thermal80 || format == PrintFormat.a5;
    final baseSize = format == PrintFormat.thermal80
        ? 22
        : (format == PrintFormat.a5 ? 20 : 32);
    final chunks = _chunkItemsSmart(allItems, baseSize);
    int startIdx = 0;
    for (int i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      final currentStart = startIdx;
      final isLast = i == chunks.length - 1;
      doc.addPage(
        pw.Page(
          pageFormat: format.pageFormat,
          margin: pw.EdgeInsets.all(format == PrintFormat.thermal80 ? 8 : 20),
          build: (_) => _invoiceSlip(
            inv,
            chunk,
            startIndex: currentStart,
            pageNo: i + 1,
            totalPages: chunks.length,
            showTotals: isLast,
            copyTag:
                format == PrintFormat.thermal80 ? 'THERMAL COPY' : 'ORIGINAL',
            compact: compact,
          ),
        ),
      );
      startIdx += chunk.length;
    }
  }
  return doc.save();
}

Future<void> openInvoicePreviewDialog(BuildContext context, JsonMap inv) async {
  PrintFormat selected = PrintFormat.a4Duplicate;
  await showGlassSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => StatefulBuilder(
      builder: (ctx, setLocal) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.88,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<PrintFormat>(
                      value: selected,
                      decoration: const InputDecoration(
                        labelText: 'Print Format',
                        isDense: true,
                      ),
                      items: PrintFormat.values
                          .map((f) => DropdownMenuItem(
                                value: f,
                                child: Text(f.label),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setLocal(() => selected = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: kSkyPrimary),
                    icon: const Icon(Icons.share, color: Colors.white),
                    tooltip: 'Share PDF',
                    onPressed: () async {
                      CounterFeedback.tapLight();
                      final bytes =
                          await buildInvoicePdfBytes(inv, format: selected);
                      await Printing.sharePdf(
                          bytes: bytes, filename: '${inv['billNo']}.pdf');
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: PdfPreview(
                key: ValueKey(selected),
                build: (_) => buildInvoicePdfBytes(inv, format: selected),
                canChangePageFormat: false,
                canChangeOrientation: false,
                canDebug: false,
                allowPrinting: true,
                allowSharing: true,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<Uint8List> buildStockPdfBytes(
  List<JsonMap> stock,
  String titleLabel,
) async {
  final doc = pw.Document();
  final now = DateTime.now();
  final dateDisp = DateFormat('dd-MM-yyyy').format(now);
  final timeDisp = DateFormat('hh:mm a').format(now);
  final totalQty =
      stock.fold<int>(0, (s, item) => s + ((item['qty'] as num?)?.toInt() ?? 0));
  final totalValue = stock.fold<double>(
    0,
    (sum, s) =>
        sum +
        (((s['qty'] as num?)?.toInt() ?? 0) *
            ((s['rate'] as num?)?.toDouble() ?? 0)),
  );

  final rows = stock.asMap().entries.map((entry) {
    final idx = entry.key + 1;
    final s = entry.value;
    final qty = (s['qty'] as num?)?.toInt() ?? 0;
    final rate = (s['rate'] as num?)?.toDouble() ?? 0;
    return [
      '$idx',
      '${s['name'] ?? ''}',
      '${s['hsn'] ?? '-'}',
      '${s['category'] ?? 'Tools'}',
      '$qty',
      fmtPdfRs(rate),
      fmtPdfRs(qty * rate),
    ];
  }).toList();

  doc.addPage(
    pw.MultiPage(
      maxPages: 200,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(18),
      header: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('$kFirmName — Stock Report ($titleLabel)',
                  style: pw.TextStyle(
                      fontSize: 14, fontWeight: pw.FontWeight.bold)),
              pw.Text('Page ${ctx.pageNumber} / ${ctx.pagesCount}',
                  style: const pw.TextStyle(
                      fontSize: 9, color: PdfColors.grey700)),
            ],
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Date: $dateDisp ($timeDisp) | Total SKUs: ${stock.length} | Total Qty: $totalQty | Stock Value: ${fmtPdfRs(totalValue)}',
            style: const pw.TextStyle(fontSize: 8.8, color: PdfColors.grey800),
          ),
          pw.Divider(thickness: 0.7),
        ],
      ),
      build: (_) => [
        pw.TableHelper.fromTextArray(
          headers: ['#', 'Item Name', 'Code/HSN', 'Category', 'Qty', 'Rate', 'Value'],
          data: rows,
          cellStyle: const pw.TextStyle(fontSize: 7.8),
          headerStyle:
              pw.TextStyle(fontSize: 8.2, fontWeight: pw.FontWeight.bold),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          cellAlignments: {
            0: pw.Alignment.center,
            4: pw.Alignment.center,
            5: pw.Alignment.centerRight,
            6: pw.Alignment.centerRight,
          },
        ),
      ],
    ),
  );
  return doc.save();
}

Future<Uint8List> buildPartyLedgerPdfBytes(
  JsonMap party,
  List<JsonMap> bills,
  List<JsonMap> payments,
  List<JsonMap> returns,
  double balance, {
  String rangeLabel = 'FY 2026-27 (01-04-2026 to 31-03-2027)',
  DateTime? startDate,
  DateTime? endDate,
}) async {
  bool inRange(dynamic rawDate) {
    if (startDate == null || endDate == null) return true;
    final d = DateTime.tryParse(rawDate?.toString() ?? '');
    if (d == null) return false;
    return !d.isBefore(startDate) && !d.isAfter(endDate);
  }

  final doc = pw.Document();
  final rows = <List<String>>[];
  double debitTotal = 0;
  double creditTotal = 0;
  final opening = (party['openingBalance'] as num?)?.toDouble() ?? 0;
  final generatedOn = DateFormat('dd-MM-yyyy hh:mm a').format(DateTime.now());

  for (final b in bills.where((x) => inRange(x['date']))) {
    final cancelled = BusinessData.isCancelled(b);
    final amt = cancelled ? 0.0 : ((b['grandTotal'] as num?)?.toDouble() ?? 0);
    debitTotal += amt;
    rows.add([
      '${b['date']}',
      'Invoice ${b['billNo']}${cancelled ? ' [CANCELLED]' : ''} (LR: ${b['biltyNo'] ?? '-'})',
      fmtPdfRs(amt),
      '-',
    ]);
  }
  for (final p in payments.where((x) => inRange(x['date']))) {
    final amt = (p['amount'] as num?)?.toDouble() ?? 0;
    creditTotal += amt;
    rows.add([
      '${p['date']}',
      'Payment ${p['note'] ?? ''} ${p['allocNote'] ?? ''}'.trim(),
      '-',
      fmtPdfRs(amt),
    ]);
  }
  for (final cn in returns.where((x) => inRange(x['date']))) {
    final amt = (cn['amount'] as num?)?.toDouble() ?? 0;
    creditTotal += amt;
    rows.add([
      '${cn['date']}',
      'Credit Note ${cn['reason'] ?? ''}',
      '-',
      fmtPdfRs(amt),
    ]);
  }

  doc.addPage(
    pw.MultiPage(
      maxPages: 100,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(20),
      header: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('$kFirmName — Party Ledger ($rangeLabel)',
                  style: pw.TextStyle(
                      fontSize: 13.5, fontWeight: pw.FontWeight.bold)),
              pw.Text('Page ${ctx.pageNumber}/${ctx.pagesCount}',
                  style: const pw.TextStyle(fontSize: 8.5)),
            ],
          ),
          pw.Text(
            'Party: ${party['name']} | Phone: ${party['phone'] ?? '-'} | Statement Date: $generatedOn',
            style: const pw.TextStyle(fontSize: 9),
          ),
          pw.Text(
            'Opening: ${fmtPdfRs(opening)} | Total Debit: ${fmtPdfRs(debitTotal)} | Total Credit: ${fmtPdfRs(creditTotal)}',
            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
          pw.Divider(thickness: 0.7),
        ],
      ),
      build: (_) => [
        pw.TableHelper.fromTextArray(
          headers: ['Date', 'Particulars', 'Debit', 'Credit'],
          data: rows,
          cellStyle: const pw.TextStyle(fontSize: 8.5),
          headerStyle:
              pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
        ),
        pw.SizedBox(height: 12),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Closing Balance: ${fmtPdfRs(balance)}',
              style:
                  pw.TextStyle(fontSize: 13.5, fontWeight: pw.FontWeight.bold)),
        ),
      ],
    ),
  );
  return doc.save();
}

Future<Uint8List> buildClosingSummaryPdfBytes({
  required String closingDateIso,
  required String monthKey,
  required int todayBillsCount,
  required double todaySales,
  required double todayPaid,
  required int monthBillsCount,
  required int monthCancelledCount,
  required double monthNetSales,
  required double monthCollected,
  required double totalPendingReceivable,
}) async {
  final parsed = parseStrictIsoDate(closingDateIso) ?? DateTime.now();
  final dispDate = DateFormat('dd-MM-yyyy (EEEE)').format(parsed);
  final generatedStamp = DateFormat('dd-MM-yyyy hh:mm a').format(DateTime.now());
  final doc = pw.Document();

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(26),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(kFirmName,
                      style: pw.TextStyle(
                          fontSize: 20, fontWeight: pw.FontWeight.bold)),
                  pw.Text('$kFirmAddress | $kFirmPhones',
                      style: const pw.TextStyle(fontSize: 9.5)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('DAILY CLOSING REPORT',
                      style: pw.TextStyle(
                          fontSize: 12, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Closing Date: $dispDate',
                      style: pw.TextStyle(
                          fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Generated: $generatedStamp IST',
                      style: const pw.TextStyle(
                          fontSize: 8.5, color: PdfColors.grey700)),
                ],
              ),
            ],
          ),
          pw.Divider(thickness: 1.2),
          pw.SizedBox(height: 12),
          pw.Text('Daily Summary ($dispDate)',
              style:
                  pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Metric', 'Value'],
            data: [
              ['Closing Date', '$dispDate ($closingDateIso)'],
              ['Active Bills Created Today', '$todayBillsCount'],
              ['Today Total Sales', fmtPdfRs(todaySales)],
              ['Today Total Collections', fmtPdfRs(todayPaid)],
            ],
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headerStyle:
                pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 18),
          pw.Text('Monthly Summary ($monthKey)',
              style:
                  pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Metric', 'Value'],
            data: [
              ['Month Period', monthKey],
              [
                'Total Bills in Month',
                '$monthBillsCount (Cancelled: $monthCancelledCount)'
              ],
              ['Month Net Sales (After Credit Notes)', fmtPdfRs(monthNetSales)],
              ['Month Total Collections', fmtPdfRs(monthCollected)],
              ['Total Pending Market Receivable', fmtPdfRs(totalPendingReceivable)],
            ],
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headerStyle:
                pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 10),
          ),
          pw.Spacer(),
          pw.Divider(thickness: 0.6),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Printed from $kFirmName App',
                  style: const pw.TextStyle(
                      fontSize: 8.5, color: PdfColors.grey700)),
              pw.Text('Authorised Signature',
                  style: pw.TextStyle(
                      fontSize: 9, fontWeight: pw.FontWeight.bold)),
            ],
          ),
        ],
      ),
    ),
  );
  return doc.save();
}
