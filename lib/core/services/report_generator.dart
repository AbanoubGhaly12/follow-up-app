import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../features/followups/data/models/followup_model.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:intl/intl.dart' as intl;

class ReportGenerator {
  static Future<Uint8List> generateFollowupPdf({
    required List<FollowupModel> followups,
    required Map<String, String> filters,
    required AppLocalizations l10n,
    required bool isRtl,
  }) async {
    final pdf = pw.Document();

    // Use a font that supports Arabic
    // Cairo is a good choice for Arabic
    final font = await PdfGoogleFonts.cairoRegular();
    final fontBold = await PdfGoogleFonts.cairoBold();

    final dateFormat = intl.DateFormat('dd/MM/yyyy');

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
        ),
        textDirection: isRtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        build: (context) => [
          _buildHeader(l10n, filters, isRtl, fontBold),
          pw.SizedBox(height: 20),
          _buildTable(followups, l10n, isRtl, dateFormat, font),
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildHeader(
    AppLocalizations l10n,
    Map<String, String> filters,
    bool isRtl,
    pw.Font fontBold,
  ) {
    return pw.Column(
      crossAxisAlignment: isRtl ? pw.CrossAxisAlignment.end : pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          l10n.followupReport,
          style: pw.TextStyle(font: fontBold, fontSize: 24, color: PdfColors.blue900),
        ),
        pw.Divider(thickness: 2, color: PdfColors.blue900),
        pw.SizedBox(height: 10),
        pw.Wrap(
          spacing: 20,
          runSpacing: 10,
          children: filters.entries.map((e) {
            return pw.Row(
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Text("${e.key}: ", style: pw.TextStyle(font: fontBold, fontSize: 12)),
                pw.Text(e.value, style: const pw.TextStyle(fontSize: 12)),
              ],
            );
          }).toList(),
        ),
      ],
    );
  }

  static pw.Widget _buildTable(
    List<FollowupModel> followups,
    AppLocalizations l10n,
    bool isRtl,
    intl.DateFormat dateFormat,
    pw.Font font,
  ) {
    final headers = [
      l10n.familyName,
      l10n.members,
      l10n.followupType,
      l10n.followupDate,
      l10n.followupNotes,
    ];

    if (isRtl) headers.reversed;

    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: followups.map((f) {
        final row = [
          f.familyName ?? '',
          f.memberName ?? '',
          _getTypeLabel(f.type, l10n),
          dateFormat.format(f.followupDate),
          f.notes,
        ];
        return isRtl ? row : row; // TableHelper handles textDirection
      }).toList(),
      border: pw.TableBorder.all(color: PdfColors.grey400),
      headerStyle: pw.TextStyle(font: font, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.blue700),
      cellHeight: 30,
      cellAlignments: {
        0: isRtl ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
        1: isRtl ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
        2: pw.Alignment.center,
        3: pw.Alignment.center,
        4: isRtl ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
      },
    );
  }

  static String _getTypeLabel(FollowupType type, AppLocalizations l10n) {
    switch (type) {
      case FollowupType.phone: return l10n.typePhone;
      case FollowupType.visit: return l10n.typeVisit;
      case FollowupType.churchMeeting: return l10n.typeMeeting;
      case FollowupType.onlineCall: return l10n.typeOnline;
      case FollowupType.birthday: return l10n.typeBirthday;
      case FollowupType.condolence: return l10n.typeCondolence;
      case FollowupType.message: return l10n.typeMessage;
      case FollowupType.greeting: return l10n.typeGreeting;
      case FollowupType.image: return l10n.typeImage;
      default: return l10n.typeOther;
    }
  }
}
