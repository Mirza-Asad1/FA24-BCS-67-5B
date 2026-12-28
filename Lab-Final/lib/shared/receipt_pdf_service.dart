import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/entities/entities.dart';
import 'formatters.dart';

/// Generates real PDF receipt documents using the `pdf` package.
abstract final class ReceiptPdfService {
  static Future<Uint8List> buildReceiptPdf({
    required ReceiptRecord receipt,
    PriceProposal? acceptedProposal,
  }) async {
    final doc = pw.Document();
    final emerald = PdfColor.fromInt(0xFF075B46);
    final deep = PdfColor.fromInt(0xFF153F3B);
    final gold = PdfColor.fromInt(0xFFC99A45);
    final muted = PdfColor.fromInt(0xFF6B7773);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color: deep,
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'FixMate',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'Home Repair Service Receipt',
                        style: pw.TextStyle(
                          color: gold,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                  pw.Text(
                    receipt.receiptNumber,
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 16),
            _row('Booking ID', '#${receipt.bookingCode}', muted),
            _row('Customer', receipt.customerName, muted),
            _row('Provider', receipt.providerName, muted),
            _row('Service', receipt.serviceLabel, muted),
            _row('Issued At', formatDateTime(receipt.issuedAt), muted),
            _row('Method', receipt.method.label, muted),
            _row('Status', receipt.statusLabel, muted),
            pw.Divider(height: 24, color: PdfColors.grey300),
            if (acceptedProposal != null) ...[
              pw.Text(
                'Approved Price Breakdown',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: deep,
                ),
              ),
              pw.SizedBox(height: 6),
              _row(
                'Service Visit / Inspection',
                formatPkr(acceptedProposal.serviceVisitPkr),
                muted,
              ),
              _row(
                'Work & Labor',
                formatPkr(acceptedProposal.laborWorkPkr),
                muted,
              ),
              if (acceptedProposal.travelChargePkr > 0)
                _row(
                  'Travel Charge',
                  formatPkr(acceptedProposal.travelChargePkr),
                  muted,
                ),
              if (acceptedProposal.discountAmountPkr > 0)
                _row(
                  'Discount',
                  '-${formatPkr(acceptedProposal.discountAmountPkr)}',
                  muted,
                ),
              pw.Divider(height: 18, color: PdfColors.grey300),
            ],
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Total Amount',
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: deep,
                  ),
                ),
                pw.Text(
                  formatPkr(receipt.amountPkr),
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                    color: emerald,
                  ),
                ),
              ],
            ),
            pw.Spacer(),
            pw.Text(
              'FixMate facilitates booking records between customers and independent professionals. Cash receipts are recorded by the provider; digital payments require verified server gateway confirmation.',
              style: pw.TextStyle(fontSize: 8.5, color: muted),
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  static pw.Widget _row(String label, String value, PdfColor muted) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 10, color: muted)),
          pw.Text(
            value,
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
