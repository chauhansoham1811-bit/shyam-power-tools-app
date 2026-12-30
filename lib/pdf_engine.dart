import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'core.dart';

const PdfColor _pdfSkyBg = PdfColor.fromInt(0xFFEFF8FF);
const PdfColor _pdfSkyDark = PdfColor.fromInt(0xFF0369A1);
const PdfColor _pdfShopBg = PdfColor.fromInt(0xFFECFDF5);
const PdfColor _pdfShopDark = PdfColor.fromInt(0xFF047857);
const PdfColor _pdfCashBg = PdfColor.fromInt(0xFFFEF3C7);
const PdfColor _pdfCashDark = PdfColor.fromInt(0xFFB45309);
const PdfColor _pdfBorder = PdfColor.fromInt(0xFF94A3B8);

String _dispDate(String? raw) {
  final s = (raw ?? '').trim();
  final dt = DateTime.tryParse(s);
  if (dt == null) return s.isEmpty ? '-' : s;
  return DateFormat('dd-MM-yyyy').format(dt);
}

bool _isShopChallan(JsonMap inv) =>
    (inv['docType']?.toString() ?? '') == kDocTypeShopTransfer ||
    (inv['partyId']?.toString() ?? '') == kShopPartyId;

bool _isCashWalkInInvoice(JsonMap inv) {
  if (_isShopChallan(inv)) return false;
  if (inv['isWalkIn'] == true || inv['isCashSale'] == true) return true;
  final pid = inv['partyId']?.toString() ?? '';
  return pid.isEmpty || pid == 'walk_in';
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

  pw.Widget cell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
    pw.TextStyle? style,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: pw.Text(text, textAlign: align, style: style ?? cellStyle),
    );
  }

  final rows = <pw.TableRow>[
    pw.TableRow(
      repeat: true,
      decoration: const pw.BoxDecoration(color: _pdfSkyBg),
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
              style:
                  const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
          pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}',
              style:
                  const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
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
                    color: _pdfSkyDark,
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
          border: pw.TableBorder.all(color: _pdfBorder, width: 0.5),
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
  int todayShopChallans = 0,
  int todayShopQty = 0,
  double todayShopValue = 0,
  int monthShopChallans = 0,
  int monthShopQty = 0,
  double monthShopValue = 0,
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
                fontSize: 10.5,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
            pw.Text(
              v,
              style: pw.TextStyle(
                fontSize: 10.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      );

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(26),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(
            kFirmName,
            style: pw.TextStyle(
              fontSize: 20,
              fontWeight: pw.FontWeight.bold,
              color: _pdfSkyDark,
            ),
          ),
          pw.Text('$kFirmAddress · Ph: $kFirmPhones',
              style: const pw.TextStyle(fontSize: 10)),
          pw.Divider(),
          pw.SizedBox(height: 6),
          pw.Text(
            'DAILY & MONTHLY CLOSING SUMMARY',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text('Closing Date: $dateDisp | Generated: $genTime',
              style: const pw.TextStyle(
                  fontSize: 9.5, color: PdfColors.grey700)),
          pw.SizedBox(height: 12),
          pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _pdfBorder),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Container(
                  color: _pdfSkyBg,
                  padding: const pw.EdgeInsets.all(8),
                  child: pw.Text(
                    '1. MARKET / WHOLESALE — TODAY ($dateDisp)',
                    style: pw.TextStyle(
                        fontSize: 10.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _pdfSkyDark),
                  ),
                ),
                row('Active Market Bills (SPT)', '$todayBillsCount'),
                pw.Divider(height: 1, color: PdfColors.grey300),
                row('Today Market Sales', fmtPdfRs(todaySales), bold: true),
                pw.Divider(height: 1, color: PdfColors.grey300),
                row('Today Collection Received', fmtPdfRs(todayPaid),
                    bold: true),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _pdfBorder),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Container(
                  color: _pdfSkyBg,
                  padding: const pw.EdgeInsets.all(8),
                  child: pw.Text(
                    '2. MARKET / WHOLESALE — MONTHLY ($monthKey)',
                    style: pw.TextStyle(
                        fontSize: 10.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _pdfSkyDark),
                  ),
                ),
                row('Total Market Bills (Cancelled)',
                    '$monthBillsCount ($monthCancelledCount cancelled)'),
                pw.Divider(height: 1, color: PdfColors.grey300),
                row('Month Net Market Sales', fmtPdfRs(monthNetSales),
                    bold: true),
                pw.Divider(height: 1, color: PdfColors.grey300),
                row('Month Collection', fmtPdfRs(monthCollected), bold: true),
                pw.Divider(height: 1, color: PdfColors.grey300),
                row('Total Market Pending Due',
                    fmtPdfRs(totalPendingReceivable),
                    bold: true),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _pdfShopDark, width: 0.7),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Container(
                  color: _pdfShopBg,
                  padding: const pw.EdgeInsets.all(8),
                  child: pw.Text(
                    '3. GODOWN TO SHOP TRANSFER (EXCLUDED FROM MARKET SALES)',
                    style: pw.TextStyle(
                        fontSize: 10.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _pdfShopDark),
                  ),
                ),
                row('Today Shop Challans (SHP)', '$todayShopChallans'),
                pw.Divider(height: 1, color: PdfColors.grey300),
                row('Today Qty Sent to Shop', '$todayShopQty'),
                pw.Divider(height: 1, color: PdfColors.grey300),
                row('Today Wholesale Value to Shop', fmtPdfRs(todayShopValue),
                    bold: true),
                pw.Divider(height: 1, color: PdfColors.grey400),
                row('Month Shop Challans ($monthKey)', '$monthShopChallans'),
                pw.Divider(height: 1, color: PdfColors.grey300),
                row('Month Total Qty to Shop', '$monthShopQty'),
                pw.Divider(height: 1, color: PdfColors.grey300),
                row('Month Wholesale Value to Shop', fmtPdfRs(monthShopValue),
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

pw.Widget _cashWatermarkOverlay(double fontSize) {
  return pw.Positioned.fill(
    child: pw.IgnorePointer(
      child: pw.Center(
        child: pw.Transform.rotate(
          angle: -0.46,
          child: pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(
                color: const PdfColor.fromInt(0x28B45309),
                width: 2.2,
              ),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Text(
              'CASH PAID',
              style: pw.TextStyle(
                fontSize: fontSize,
                fontWeight: pw.FontWeight.bold,
                letterSpacing: 4,
                color: const PdfColor.fromInt(0x28B45309),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

pw.Widget _buildInvoiceCopyBlock({
  required JsonMap inv,
  required String copyTag,
  required bool compact,
  required bool fillHeight,
}) {
  final items = ((inv['items'] as List?) ?? const [])
      .map((e) => JsonMap.from(e as Map))
      .toList();
  final isShop = _isShopChallan(inv);
  final isCash = _isCashWalkInInvoice(inv);
  final isEstimate = inv['docType'] == kDocTypeEstimate;
  final isCancelled = inv['status'] == 'cancelled';
  final billNo = inv['billNo']?.toString() ?? '-';
  final dateDisp = _dispDate(inv['date']?.toString());
  final partyName = isShop
      ? kShopPartyName
      : (inv['partyName']?.toString() ?? 'Cash Customer');
  final partyPhone = isShop ? '' : (inv['partyPhone']?.toString() ?? '');
  final biltyNo = inv['biltyNo']?.toString() ?? '';
  final discount = (inv['discount'] as num?)?.toDouble() ?? 0;
  final transport = (inv['transport'] as num?)?.toDouble() ?? 0;
  final grandTotal = (inv['grandTotal'] as num?)?.toDouble() ?? 0;
  final prevBal =
      (isShop || isCash) ? 0.0 : ((inv['previousBalance'] as num?)?.toDouble() ?? 0);
  final netPayable = (isShop || isCash)
      ? grandTotal
      : ((inv['netPayable'] as num?)?.toDouble() ?? grandTotal);
  final rawSum = items.fold<double>(
    0,
    (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0),
  );
  final totalQty = items.fold<int>(
    0,
    (s, e) => s + ((e['qty'] as num?)?.toInt() ?? 0),
  );

  final accentBg = isShop ? _pdfShopBg : _pdfSkyBg;
  final accentDark = isShop ? _pdfShopDark : _pdfSkyDark;

  final fs = compact ? 9.0 : 10.0;
  final titleFs = compact ? 15.0 : 18.0;

  pw.Widget cell(
    String t, {
    pw.TextAlign align = pw.TextAlign.left,
    bool bold = false,
  }) {
    return pw.Padding(
      padding: pw.EdgeInsets.symmetric(
        horizontal: compact ? 5 : 6,
        vertical: compact ? 4 : 5,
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

  final itemsTable = pw.Table(
    border: const pw.TableBorder(
      horizontalInside: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
      verticalInside: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
      bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
    ),
    columnWidths: const {
      0: pw.FixedColumnWidth(24),
      1: pw.FlexColumnWidth(3.6),
      2: pw.FixedColumnWidth(38),
      3: pw.FixedColumnWidth(70),
      4: pw.FixedColumnWidth(80),
    },
    children: [
      pw.TableRow(
        decoration: pw.BoxDecoration(color: accentBg),
        children: [
          cell('#', align: pw.TextAlign.center, bold: true),
          cell('Item Description', bold: true),
          cell('Qty', align: pw.TextAlign.right, bold: true),
          cell(isShop ? 'Wholesale' : 'Rate',
              align: pw.TextAlign.right, bold: true),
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
            cell(fmtPdfRs(amt), align: pw.TextAlign.right, bold: true),
          ],
        );
      }),
    ],
  );

  final tableSection = pw.Container(
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _pdfBorder, width: 0.6),
    ),
    alignment: pw.Alignment.topLeft,
    child: itemsTable,
  );

  final cardBody = pw.Container(
    padding: pw.EdgeInsets.all(compact ? 10 : 14),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: PdfColors.grey700, width: 1.0),
      borderRadius: pw.BorderRadius.circular(3),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      mainAxisSize: fillHeight ? pw.MainAxisSize.max : pw.MainAxisSize.min,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: pw.BoxDecoration(
            color: accentBg,
            border: pw.Border.all(color: _pdfBorder, width: 0.5),
            borderRadius: pw.BorderRadius.circular(2),
          ),
          child: pw.Row(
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
                      color: accentDark,
                    ),
                  ),
                  pw.SizedBox(height: 1),
                  pw.Text(kFirmAddress,
                      style: pw.TextStyle(fontSize: fs - 0.5)),
                  pw.Text('Ph: $kFirmPhones',
                      style: pw.TextStyle(
                        fontSize: fs - 0.5,
                        fontWeight: pw.FontWeight.bold,
                      )),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    isShop
                        ? 'SHOP TRANSFER CHALLAN'
                        : (isEstimate ? 'ESTIMATE / ROUGH' : 'INVOICE'),
                    style: pw.TextStyle(
                      fontSize: compact ? 11.5 : 13.5,
                      fontWeight: pw.FontWeight.bold,
                      color: accentDark,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Row(
                    mainAxisSize: pw.MainAxisSize.min,
                    children: [
                      if (isCash && !isCancelled) ...[
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          margin: const pw.EdgeInsets.only(right: 4),
                          decoration: pw.BoxDecoration(
                            color: _pdfCashBg,
                            border:
                                pw.Border.all(color: _pdfCashDark, width: 0.7),
                            borderRadius: pw.BorderRadius.circular(2),
                          ),
                          child: pw.Text(
                            'CASH PAID',
                            style: pw.TextStyle(
                              fontSize: fs - 1.5,
                              color: _pdfCashDark,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.white,
                          border: pw.Border.all(color: accentDark, width: 0.6),
                          borderRadius: pw.BorderRadius.circular(2),
                        ),
                        child: pw.Text(
                          isShop
                              ? (copyTag == 'ORIGINAL COPY'
                                  ? 'GODOWN COPY'
                                  : 'SHOP COPY')
                              : copyTag,
                          style: pw.TextStyle(
                            fontSize: fs - 1.5,
                            color: accentDark,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (isCancelled)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(top: 2),
                      child: pw.Text(
                        '[CANCELLED]',
                        style: pw.TextStyle(
                          fontSize: fs,
                          color: PdfColors.red,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 6),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _pdfBorder, width: 0.5),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Text(
                  isShop
                      ? 'To: $partyName (Internal Transfer)'
                      : 'Party: $partyName${partyPhone.isNotEmpty ? ' ($partyPhone)' : ''}${isCash ? ' · CASH' : ''}',
                  style: pw.TextStyle(
                      fontSize: fs, fontWeight: pw.FontWeight.bold),
                ),
              ),
              pw.Text(
                '${isShop ? 'Challan' : 'Bill'}: $billNo  |  Date: $dateDisp${biltyNo.isNotEmpty ? '  |  Note: $biltyNo' : ''}',
                style:
                    pw.TextStyle(fontSize: fs, fontWeight: pw.FontWeight.bold),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 6),
        if (fillHeight) pw.Expanded(child: tableSection) else tableSection,
        pw.SizedBox(height: 8),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _pdfBorder, width: 0.5),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Total Items: ${items.length}  |  Total Qty: $totalQty',
                      style: pw.TextStyle(
                        fontSize: fs - 0.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      isShop
                          ? 'Internal Stock Transfer · Not a Market Sale Invoice'
                          : (isCash
                              ? 'Received in Cash · Added to Daily Collection · Subject to Surat Jurisdiction'
                              : 'Terms: 21-Day Payment Cycle · Subject to Surat Jurisdiction'),
                      style: pw.TextStyle(
                        fontSize: fs - 1.2,
                        color: PdfColors.grey700,
                      ),
                    ),
                    pw.SizedBox(height: compact ? 22 : 30),
                    pw.Row(
                      children: [
                        pw.Text(
                          isShop ? 'Received By (Shop)' : 'Receiver Sign',
                          style: pw.TextStyle(
                            fontSize: fs - 0.5,
                            color: PdfColors.grey700,
                          ),
                        ),
                        pw.SizedBox(width: 44),
                        pw.Text(
                          isShop ? 'Sent By (Godown)' : 'For, $kFirmName',
                          style: pw.TextStyle(
                            fontSize: fs,
                            fontWeight: pw.FontWeight.bold,
                            color: accentDark,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Container(
                width: compact ? 185 : 210,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Sub Total:',
                            style: pw.TextStyle(fontSize: fs)),
                        pw.Text(fmtPdfRs(rawSum),
                            style: pw.TextStyle(fontSize: fs)),
                      ],
                    ),
                    if (!isShop && discount > 0)
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('Discount:',
                              style: pw.TextStyle(fontSize: fs)),
                          pw.Text('- ${fmtPdfRs(discount)}',
                              style: pw.TextStyle(fontSize: fs)),
                        ],
                      ),
                    if (!isShop && transport > 0)
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('Transport / LR:',
                              style: pw.TextStyle(fontSize: fs)),
                          pw.Text('+ ${fmtPdfRs(transport)}',
                              style: pw.TextStyle(fontSize: fs)),
                        ],
                      ),
                    pw.Divider(height: 6, thickness: 0.6),
                    pw.Container(
                      color: accentBg,
                      padding: const pw.EdgeInsets.symmetric(
                          horizontal: 4, vertical: 3),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                              isShop
                                  ? 'Total Value:'
                                  : (isCash ? 'Cash Received:' : 'Bill Total:'),
                              style: pw.TextStyle(
                                  fontSize: fs + 1.0,
                                  fontWeight: pw.FontWeight.bold,
                                  color: accentDark)),
                          pw.Text(fmtPdfRs(grandTotal),
                              style: pw.TextStyle(
                                  fontSize: fs + 1.0,
                                  fontWeight: pw.FontWeight.bold,
                                  color: accentDark)),
                        ],
                      ),
                    ),
                    if (!isShop && !isCash && prevBal > 0) ...[
                      pw.SizedBox(height: 3),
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
                                  fontSize: fs + 1.0,
                                  fontWeight: pw.FontWeight.bold)),
                          pw.Text(fmtPdfRs(netPayable),
                              style: pw.TextStyle(
                                  fontSize: fs + 1.0,
                                  fontWeight: pw.FontWeight.bold)),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  if (!isCash || isCancelled) return cardBody;
  return pw.Stack(
    children: [
      cardBody,
      _cashWatermarkOverlay(compact ? 34 : 46),
    ],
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
  final isShop = _isShopChallan(inv);
  final isCash = _isCashWalkInInvoice(inv);

  if (format == PrintFormat.thermal80) {
    final billNo = inv['billNo']?.toString() ?? '-';
    final dateDisp = _dispDate(inv['date']?.toString());
    final partyName = isShop
        ? kShopPartyName
        : (inv['partyName']?.toString() ?? 'Cash Customer');
    final grandTotal = (inv['grandTotal'] as num?)?.toDouble() ?? 0;
    final prevBal = (isShop || isCash)
        ? 0.0
        : ((inv['previousBalance'] as num?)?.toDouble() ?? 0);
    final netPayable = (isShop || isCash)
        ? grandTotal
        : ((inv['netPayable'] as num?)?.toDouble() ?? grandTotal);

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
            pw.Text(
              isShop ? 'SHOP TRANSFER CHALLAN' : kFirmAddress,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 7.5),
            ),
            if (isCash)
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 2),
                child: pw.Text(
                  '*** CASH PAID ***',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _pdfCashDark),
                ),
              ),
            if (!isShop)
              pw.Text('Ph: $kFirmPhones',
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 7.5)),
            pw.Divider(height: 6),
            pw.Text('${isShop ? 'Challan' : 'Bill'}: $billNo | $dateDisp',
                style: pw.TextStyle(
                    fontSize: 8, fontWeight: pw.FontWeight.bold)),
            pw.Text('${isShop ? 'To' : 'Party'}: $partyName',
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
                pw.Text(
                    isShop
                        ? 'TOTAL VALUE'
                        : (isCash ? 'CASH PAID' : 'BILL TOTAL'),
                    style: pw.TextStyle(
                        fontSize: 9, fontWeight: pw.FontWeight.bold)),
                pw.Text(fmtPdfRs(grandTotal),
                    style: pw.TextStyle(
                        fontSize: 9, fontWeight: pw.FontWeight.bold)),
              ],
            ),
            if (!isShop && !isCash && prevBal > 0) ...[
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
            pw.Text(
              isShop
                  ? 'Internal Transfer - Godown to Shop'
                  : (isCash
                      ? 'Received in Cash - Thank you!'
                      : 'Thank you for your business!'),
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 7.5),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  if (format == PrintFormat.a4Duplicate && items.length <= 8) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(14),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Expanded(
              child: _buildInvoiceCopyBlock(
                inv: inv,
                copyTag: 'ORIGINAL COPY',
                compact: true,
                fillHeight: true,
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 6),
              child: pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Divider(
                      borderStyle: pw.BorderStyle.dashed,
                      thickness: 0.9,
                      color: PdfColors.grey600,
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8),
                    child: pw.Text(
                      'CUT HERE',
                      style: pw.TextStyle(
                        fontSize: 7.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey600,
                      ),
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Divider(
                      borderStyle: pw.BorderStyle.dashed,
                      thickness: 0.9,
                      color: PdfColors.grey600,
                    ),
                  ),
                ],
              ),
            ),
            pw.Expanded(
              child: _buildInvoiceCopyBlock(
                inv: inv,
                copyTag: 'DUPLICATE COPY',
                compact: true,
                fillHeight: true,
              ),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  if (format == PrintFormat.a4Single && items.length <= 18) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(18),
        build: (_) => _buildInvoiceCopyBlock(
          inv: inv,
          copyTag: 'ORIGINAL COPY',
          compact: false,
          fillHeight: true,
        ),
      ),
    );
    return doc.save();
  }

  if (format == PrintFormat.a5 && items.length <= 8) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(12),
        build: (_) => _buildInvoiceCopyBlock(
          inv: inv,
          copyTag: 'ORIGINAL COPY',
          compact: true,
          fillHeight: true,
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
            fillHeight: false,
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
  final isShop = _isShopChallan(inv);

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
                      '${isShop ? 'Shop Challan' : 'Invoice'} Preview · $billNo',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: kInkDark,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(ctx).maybePop(),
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
                      selectedColor: isShop ? const Color(0xFFECFDF5) : kSkyTint,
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
