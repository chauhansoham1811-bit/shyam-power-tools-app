import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'core.dart';

String _dispDate(String? raw) {
  final s = (raw ?? '').trim();
  final dt = DateTime.tryParse(s);
  if (dt == null) return s.isEmpty ? '-' : s;
  return DateFormat('dd-MM-yyyy').format(dt);
}

Future<Uint8List> buildFullStockPdfBytes(List<JsonMap> stock) async {
  final doc = pw.Document();
  final todayDisp = DateFormat('dd-MM-yyyy HH:mm').format(DateTime.now());
  final totalQty = stock.fold<int>(
    0,
    (s, e) => s + ((e['qty'] as num?)?.toInt() ?? 0),
  );
  final totalVal = stock.fold<double>(
    0,
    (s, e) {
      final q = (e['qty'] as num?)?.toInt() ?? 0;
      final r = (e['rate'] as num?)?.toDouble() ?? 0;
      return s + (q * r);
    },
  );

  final headerCellStyle = pw.TextStyle(
    fontSize: 8.5,
    fontWeight: pw.FontWeight.bold,
  );
  const cellStyle = pw.TextStyle(fontSize: 8);

  pw.Widget cell(String text, {pw.TextAlign align = pw.TextAlign.left, pw.TextStyle? style}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: pw.Text(text, textAlign: align, style: style ?? cellStyle),
    );
  }

  final rows = <pw.TableRow>[
    pw.TableRow(
      repeat: true,
      decoration: const pw.BoxDecoration(color: PdfColors.grey200),
      children: [
        cell('#', align: pw.TextAlign.center, style: headerCellStyle),
        cell('Item Name', style: headerCellStyle),
        cell('Category', style: headerCellStyle),
        cell('HSN', style: headerCellStyle),
        cell('Qty', align: pw.TextAlign.right, style: headerCellStyle),
        cell('Rate', align: pw.TextAlign.right, style: headerCellStyle),
        cell('Value', align: pw.TextAlign.right, style: headerCellStyle),
      ],
    ),
  ];

  for (int i = 0; i < stock.length; i++) {
    final s = stock[i];
    final qty = (s['qty'] as num?)?.toInt() ?? 0;
    final rate = (s['rate'] as num?)?.toDouble() ?? 0;
    final val = qty * rate;
    rows.add(
      pw.TableRow(
        children: [
          cell('${i + 1}', align: pw.TextAlign.center),
          cell(s['name']?.toString() ?? '-'),
          cell(s['category']?.toString() ?? 'Tools'),
          cell((s['hsn']?.toString().isNotEmpty ?? false)
              ? s['hsn'].toString()
              : '-'),
          cell('$qty', align: pw.TextAlign.right),
          cell(fmtPdfRs(rate), align: pw.TextAlign.right),
          cell(fmtPdfRs(val), align: pw.TextAlign.right),
        ],
      ),
    );
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(20),
      footer: (ctx) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('$kFirmName · Stock Register',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
          pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
        ],
      ),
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
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(kFirmAddress, style: const pw.TextStyle(fontSize: 9)),
                pw.Text('Ph: $kFirmPhones',
                    style: const pw.TextStyle(fontSize: 9)),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  'COMPLETE STOCK LIST',
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text('Date: $todayDisp',
                    style: const pw.TextStyle(fontSize: 9)),
                pw.Text(
                  'SKUs: ${stock.length} | Total Qty: $totalQty',
                  style: pw.TextStyle(
                      fontSize: 9, fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Total Stock Value: ${fmtPdfRs(totalVal)}',
                  style: pw.TextStyle(
                      fontSize: 9, fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          columnWidths: const {
            0: pw.FixedColumnWidth(26),
            1: pw.FlexColumnWidth(3.2),
            2: pw.FlexColumnWidth(1.4),
            3: pw.FlexColumnWidth(1.1),
            4: pw.FixedColumnWidth(38),
            5: pw.FixedColumnWidth(66),
            6: pw.FixedColumnWidth(74),
          },
          children: rows,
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
  final doc = pw.Document();
  final dateDisp = _dispDate(closingDateIso);
  final genTime = DateFormat('dd-MM-yyyy HH:mm').format(DateTime.now());

  pw.Widget row(String k, String v, {bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 8),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              k,
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
            pw.Text(
              v,
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      );

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(
            kFirmName,
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text('$kFirmAddress · Ph: $kFirmPhones',
              style: const pw.TextStyle(fontSize: 10)),
          pw.Divider(),
          pw.SizedBox(height: 8),
          pw.Text(
            'DAILY & MONTHLY CLOSING SUMMARY',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text('Closing Date: $dateDisp | Generated: $genTime',
              style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700)),
          pw.SizedBox(height: 14),
          pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Container(
                  color: PdfColors.grey200,
                  padding: const pw.EdgeInsets.all(8),
                  child: pw.Text(
                    'TODAY ($dateDisp)',
                    style: pw.TextStyle(
                        fontSize: 11, fontWeight: pw.FontWeight.bold),
                  ),
                ),
                row('Active Bills Created', '$todayBillsCount'),
                pw.Divider(height: 1, color: PdfColors.grey300),
                row('Today Net Sales', fmtPdfRs(todaySales), bold: true),
                pw.Divider(height: 1, color: PdfColors.grey300),
                row('Today Collection Received', fmtPdfRs(todayPaid),
                    bold: true),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Container(
                  color: PdfColors.grey200,
                  padding: const pw.EdgeInsets.all(8),
                  child: pw.Text(
                    'MONTHLY OVERVIEW ($monthKey)',
                    style: pw.TextStyle(
                        fontSize: 11, fontWeight: pw.FontWeight.bold),
                  ),
                ),
                row('Total Bills (Cancelled)',
                    '$monthBillsCount ($monthCancelledCount cancelled)'),
                pw.Divider(height: 1, color: PdfColors.grey300),
                row('Month Net Sales', fmtPdfRs(monthNetSales), bold: true),
                pw.Divider(height: 1, color: PdfColors.grey300),
                row('Month Collection', fmtPdfRs(monthCollected), bold: true),
                pw.Divider(height: 1, color: PdfColors.grey300),
                row('Total Market Pending Due',
                    fmtPdfRs(totalPendingReceivable),
                    bold: true),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  return doc.save();
}

pw.Widget _buildInvoiceCopyBlock({
  required JsonMap inv,
  required String copyTag,
  required bool compact,
}) {
  final items = ((inv['items'] as List?) ?? const [])
      .map((e) => JsonMap.from(e as Map))
      .toList();
  final isEstimate = inv['docType'] == 'estimate';
  final isCancelled = inv['status'] == 'cancelled';
  final billNo = inv['billNo']?.toString() ?? '-';
  final dateDisp = _dispDate(inv['date']?.toString());
  final partyName = inv['partyName']?.toString() ?? 'Cash Customer';
  final partyPhone = inv['partyPhone']?.toString() ?? '';
  final biltyNo = inv['biltyNo']?.toString() ?? '';
  final discount = (inv['discount'] as num?)?.toDouble() ?? 0;
  final transport = (inv['transport'] as num?)?.toDouble() ?? 0;
  final grandTotal = (inv['grandTotal'] as num?)?.toDouble() ?? 0;
  final prevBal = (inv['previousBalance'] as num?)?.toDouble() ?? 0;
  final netPayable = (inv['netPayable'] as num?)?.toDouble() ?? grandTotal;
  final rawSum = items.fold<double>(
    0,
    (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0),
  );

  final fs = compact ? 7.5 : 9.0;
  final titleFs = compact ? 12.5 : 15.0;

  pw.Widget cell(String t,
      {pw.TextAlign align = pw.TextAlign.left, bool bold = false}) {
    return pw.Padding(
      padding: pw.EdgeInsets.symmetric(
        horizontal: compact ? 3 : 5,
        vertical: compact ? 2 : 3.5,
      ),
      child: pw.Text(
        t,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: fs,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  return pw.Container(
    padding: pw.EdgeInsets.all(compact ? 8 : 12),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: PdfColors.grey500, width: 0.7),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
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
                    fontSize: titleFs,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(kFirmAddress, style: pw.TextStyle(fontSize: fs)),
                pw.Text('Ph: $kFirmPhones', style: pw.TextStyle(fontSize: fs)),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  isEstimate ? 'ESTIMATE / ROUGH' : 'INVOICE',
                  style: pw.TextStyle(
                    fontSize: compact ? 9.5 : 11.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  copyTag,
                  style: pw.TextStyle(
                    fontSize: fs - 0.5,
                    color: PdfColors.grey700,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                if (isCancelled)
                  pw.Text(
                    '[CANCELLED]',
                    style: pw.TextStyle(
                      fontSize: fs,
                      color: PdfColors.red,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
              ],
            ),
          ],
        ),
        pw.Divider(height: compact ? 6 : 10, thickness: 0.6),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              child: pw.Text(
                'Party: $partyName${partyPhone.isNotEmpty ? ' ($partyPhone)' : ''}',
                style:
                    pw.TextStyle(fontSize: fs, fontWeight: pw.FontWeight.bold),
              ),
            ),
            pw.Text(
              'Bill: $billNo | Date: $dateDisp${biltyNo.isNotEmpty ? ' | LR: $biltyNo' : ''}',
              style: pw.TextStyle(fontSize: fs, fontWeight: pw.FontWeight.bold),
            ),
          ],
        ),
        pw.SizedBox(height: compact ? 4 : 7),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          columnWidths: const {
            0: pw.FixedColumnWidth(20),
            1: pw.FlexColumnWidth(3.5),
            2: pw.FixedColumnWidth(30),
            3: pw.FixedColumnWidth(58),
            4: pw.FixedColumnWidth(66),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [
                cell('#', align: pw.TextAlign.center, bold: true),
                cell('Item Description', bold: true),
                cell('Qty', align: pw.TextAlign.right, bold: true),
                cell('Rate', align: pw.TextAlign.right, bold: true),
                cell('Amount', align: pw.TextAlign.right, bold: true),
              ],
            ),
            ...items.asMap().entries.map((entry) {
              final idx = entry.key + 1;
              final it = entry.value;
              final name = it['name']?.toString() ?? '-';
              final hsn = it['hsn']?.toString() ?? '';
              final note = it['note']?.toString() ?? '';
              final desc = StringBuffer(name);
              if (hsn.isNotEmpty) desc.write(' [$hsn]');
              if (note.isNotEmpty) desc.write(' ($note)');
              final qty = (it['qty'] as num?)?.toInt() ?? 0;
              final rate = (it['rate'] as num?)?.toDouble() ?? 0;
              final amt = (it['amount'] as num?)?.toDouble() ?? 0;
              return pw.TableRow(
                children: [
                  cell('$idx', align: pw.TextAlign.center),
                  cell(desc.toString()),
                  cell('$qty', align: pw.TextAlign.right),
                  cell(fmtPdfRs(rate), align: pw.TextAlign.right),
                  cell(fmtPdfRs(amt), align: pw.TextAlign.right),
                ],
              );
            }),
          ],
        ),
        pw.SizedBox(height: compact ? 4 : 7),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Terms: 21-Day Payment Cycle · Subject to Surat Jurisdiction',
                  style: pw.TextStyle(
                      fontSize: fs - 1, color: PdfColors.grey700),
                ),
                pw.SizedBox(height: compact ? 10 : 18),
                pw.Text(
                  'For, $kFirmName',
                  style: pw.TextStyle(
                      fontSize: fs, fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
            pw.Container(
              width: compact ? 155 : 185,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('Sub Total:', style: pw.TextStyle(fontSize: fs)),
                      pw.Text(fmtPdfRs(rawSum),
                          style: pw.TextStyle(fontSize: fs)),
                    ],
                  ),
                  if (discount > 0)
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Discount:', style: pw.TextStyle(fontSize: fs)),
                        pw.Text('- ${fmtPdfRs(discount)}',
                            style: pw.TextStyle(fontSize: fs)),
                      ],
                    ),
                  if (transport > 0)
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Transport / LR:',
                            style: pw.TextStyle(fontSize: fs)),
                        pw.Text('+ ${fmtPdfRs(transport)}',
                            style: pw.TextStyle(fontSize: fs)),
                      ],
                    ),
                  pw.Divider(height: 5, thickness: 0.5),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('Bill Total:',
                          style: pw.TextStyle(
                              fontSize: fs + 0.5,
                              fontWeight: pw.FontWeight.bold)),
                      pw.Text(fmtPdfRs(grandTotal),
                          style: pw.TextStyle(
                              fontSize: fs + 0.5,
                              fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                  if (prevBal > 0) ...[
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Previous Due:',
                            style: pw.TextStyle(fontSize: fs)),
                        pw.Text(fmtPdfRs(prevBal),
                            style: pw.TextStyle(fontSize: fs)),
                      ],
                    ),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Net Payable:',
                            style: pw.TextStyle(
                                fontSize: fs + 0.8,
                                fontWeight: pw.FontWeight.bold)),
                        pw.Text(fmtPdfRs(netPayable),
                            style: pw.TextStyle(
                                fontSize: fs + 0.8,
                                fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

Future<Uint8List> buildInvoicePdfBytes(
  JsonMap inv,
  PrintFormat format,
) async {
  final doc = pw.Document();
  final items = ((inv['items'] as List?) ?? const [])
      .map((e) => JsonMap.from(e as Map))
      .toList();

  if (format == PrintFormat.thermal80) {
    final billNo = inv['billNo']?.toString() ?? '-';
    final dateDisp = _dispDate(inv['date']?.toString());
    final partyName = inv['partyName']?.toString() ?? 'Cash Customer';
    final grandTotal = (inv['grandTotal'] as num?)?.toDouble() ?? 0;
    final prevBal = (inv['previousBalance'] as num?)?.toDouble() ?? 0;
    final netPayable = (inv['netPayable'] as num?)?.toDouble() ?? grandTotal;

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(8),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Text(
              kFirmName,
              textAlign: pw.TextAlign.center,
              style:
                  pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(kFirmAddress,
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 7.5)),
            pw.Text('Ph: $kFirmPhones',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 7.5)),
            pw.Divider(height: 6),
            pw.Text('Bill: $billNo | $dateDisp',
                style: pw.TextStyle(
                    fontSize: 8, fontWeight: pw.FontWeight.bold)),
            pw.Text('Party: $partyName',
                style: const pw.TextStyle(fontSize: 8)),
            pw.Divider(height: 6),
            ...items.map((it) {
              final q = (it['qty'] as num?)?.toInt() ?? 0;
              final r = (it['rate'] as num?)?.toDouble() ?? 0;
              final a = (it['amount'] as num?)?.toDouble() ?? 0;
              return pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(it['name']?.toString() ?? '-',
                        style: pw.TextStyle(
                            fontSize: 8, fontWeight: pw.FontWeight.bold)),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('$q x ${fmtPdfRs(r)}',
                            style: const pw.TextStyle(fontSize: 7.5)),
                        pw.Text(fmtPdfRs(a),
                            style: pw.TextStyle(
                                fontSize: 8, fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                  ],
                ),
              );
            }),
            pw.Divider(height: 6),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('BILL TOTAL',
                    style: pw.TextStyle(
                        fontSize: 9, fontWeight: pw.FontWeight.bold)),
                pw.Text(fmtPdfRs(grandTotal),
                    style: pw.TextStyle(
                        fontSize: 9, fontWeight: pw.FontWeight.bold)),
              ],
            ),
            if (prevBal > 0) ...[
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Prev Due:', style: const pw.TextStyle(fontSize: 8)),
                  pw.Text(fmtPdfRs(prevBal),
                      style: const pw.TextStyle(fontSize: 8)),
                ],
              ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('NET PAYABLE',
                      style: pw.TextStyle(
                          fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                  pw.Text(fmtPdfRs(netPayable),
                      style: pw.TextStyle(
                          fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                ],
              ),
            ],
            pw.SizedBox(height: 6),
            pw.Text('Thank you for your business!',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 7.5)),
          ],
        ),
      ),
    );
    return doc.save();
  }

  if (format == PrintFormat.a4Duplicate && items.length <= 12) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(14),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            _buildInvoiceCopyBlock(
              inv: inv,
              copyTag: 'ORIGINAL COPY',
              compact: true,
            ),
            pw.SizedBox(height: 10),
            pw.Divider(borderStyle: pw.BorderStyle.dashed, thickness: 0.7),
            pw.SizedBox(height: 10),
            _buildInvoiceCopyBlock(
              inv: inv,
              copyTag: 'DUPLICATE COPY',
              compact: true,
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  final copies = format == PrintFormat.a4Duplicate
      ? const ['ORIGINAL COPY', 'DUPLICATE COPY']
      : const ['ORIGINAL COPY'];

  for (final tag in copies) {
    doc.addPage(
      pw.MultiPage(
        pageFormat: format.pageFormat,
        margin: const pw.EdgeInsets.all(16),
        build: (_) => [
          _buildInvoiceCopyBlock(
            inv: inv,
            copyTag: tag,
            compact: format == PrintFormat.a5,
          ),
        ],
      ),
    );
  }

  return doc.save();
}

Future<void> openInvoicePreviewDialog(
  BuildContext context,
  JsonMap inv,
) async {
  PrintFormat selected = PrintFormat.a4Duplicate;
  final billNo = inv['billNo']?.toString() ?? 'invoice';

  await showGlassSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => StatefulBuilder(
      builder: (ctx, setLocal) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.88,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Invoice Preview · $billNo',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: kInkDark,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: PrintFormat.values.map((f) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      selectedColor: kSkyTint,
                      label: Text(
                        f.label,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      selected: selected == f,
                      onSelected: (_) => setLocal(() => selected = f),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: PdfPreview(
                key: ValueKey(selected),
                build: (_) => buildInvoicePdfBytes(inv, selected),
                pdfFileName: '${billNo}_${selected.name}.pdf',
                allowPrinting: true,
                allowSharing: true,
                canChangeOrientation: false,
                canChangePageFormat: false,
                canDebug: false,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
