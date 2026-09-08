import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfHelper {
  static void _log(String message) {
    debugPrint('[PdfHelper] $message');
  }

  // Rasterizes Undinian font text into PNG bytes using ui.ParagraphBuilder 
  // to ensure ligatures render 100% identically to the app UI.
  static Future<Uint8List> _renderUndinianToImage(String text, {double fontSize = 48.0}) async {
    try {
      final builder = ui.ParagraphBuilder(
        ui.ParagraphStyle(
          textAlign: ui.TextAlign.left,
          textDirection: ui.TextDirection.ltr,
        ),
      )
        ..pushStyle(ui.TextStyle(
          fontFamily: 'Undinian',
          fontSize: fontSize,
          color: const ui.Color(0xFF000000),
        ))
        ..addText(text);

      final paragraph = builder.build();
      paragraph.layout(const ui.ParagraphConstraints(width: 2000));

      final width = paragraph.maxIntrinsicWidth.ceil();
      final height = paragraph.height.ceil();

      if (width <= 0 || height <= 0) {
        return Uint8List(0);
      }

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      
      canvas.drawParagraph(paragraph, ui.Offset.zero);
      
      final picture = recorder.endRecording();
      final image = await picture.toImage(width + 10, height + 10);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData!.buffer.asUint8List();
    } catch (e) {
      _log('Error rendering Undinian image: $e');
      return Uint8List(0);
    }
  }

  static Future<void> generateGlossingPdf({
    List<Map<String, String>>? glossingEntries,
    List<dynamic>? glossingRows,
    String? documentTitle,
    String? title,
  }) async {
    _log('generateGlossingPdf called.');
    final pdf = pw.Document();

    pw.Font? charisFont;
    try {
      final charisFontData = await rootBundle.load('assets/fonts/charisRegular.ttf');
      charisFont = pw.Font.ttf(charisFontData);
    } catch (_) {
      charisFont = pw.Font.helvetica();
    }

    final docTitle = documentTitle ?? title ?? 'Linguistic Glossing Analysis';

    List<Map<String, String>> normalizedEntries = [];
    List<Uint8List?> undinianImages = [];

    if (glossingRows != null) {
      for (var row in glossingRows) {
        try {
          final uText = row.undinian.text ?? '';
          final iText = row.ipa.text ?? '';
          final lText = row.leipzig.text ?? '';
          final eText = row.english.text ?? '';

          normalizedEntries.add({
            'undinian': uText,
            'ipa': iText,
            'leipzig': lText,
            'english': eText,
          });

          if (uText.isNotEmpty) {
            final imgBytes = await _renderUndinianToImage(uText);
            undinianImages.add(imgBytes);
          } else {
            undinianImages.add(null);
          }
        } catch (_) {}
      }
    } else if (glossingEntries != null) {
      for (var entry in glossingEntries) {
        final uText = entry['undinian'] ?? '';
        normalizedEntries.add(entry);
        if (uText.isNotEmpty) {
          final imgBytes = await _renderUndinianToImage(uText);
          undinianImages.add(imgBytes);
        } else {
          undinianImages.add(null);
        }
      }
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => [
          pw.Text(
            docTitle,
            style: pw.TextStyle(
              fontSize: 22,
              fontWeight: pw.FontWeight.bold,
              font: charisFont,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Container(height: 1.5, color: PdfColors.grey400),
          pw.SizedBox(height: 20),
          ...normalizedEntries.asMap().entries.map((mapEntry) {
            final index = mapEntry.key;
            final entry = mapEntry.value;

            final undinianText = entry['undinian'] ?? '';
            final ipaText = entry['ipa'] ?? '';
            final leipzigText = entry['leipzig'] ?? '';
            final englishText = entry['english'] ?? '';
            final uImage = (index < undinianImages.length) ? undinianImages[index] : null;

            return pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 20),
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300, width: 1),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '(${index + 1})',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey600,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  if (uImage != null && uImage.isNotEmpty) ...[
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.SizedBox(
                          width: 80,
                          child: pw.Text(
                            'Undinian:',
                            style: pw.TextStyle(
                              fontSize: 10,
                              font: charisFont,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Image(
                            pw.MemoryImage(uImage),
                            height: 24,
                            alignment: pw.Alignment.centerLeft,
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 6),
                  ] else if (undinianText.isNotEmpty) ...[
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.SizedBox(
                          width: 80,
                          child: pw.Text(
                            'Undinian:',
                            style: pw.TextStyle(
                              fontSize: 10,
                              font: charisFont,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Text(
                            undinianText,
                            style: pw.TextStyle(
                              font: charisFont,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 6),
                  ],
                  if (ipaText.isNotEmpty) ...[
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.SizedBox(
                          width: 80,
                          child: pw.Text(
                            'IPA:',
                            style: pw.TextStyle(
                              fontSize: 10,
                              font: charisFont,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Text(
                            ipaText,
                            style: pw.TextStyle(
                              font: charisFont,
                              fontSize: 12,
                              fontStyle: pw.FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 6),
                  ],
                  if (leipzigText.isNotEmpty) ...[
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.SizedBox(
                          width: 80,
                          child: pw.Text(
                            'Leipzig:',
                            style: pw.TextStyle(
                              fontSize: 10,
                              font: charisFont,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Text(
                            leipzigText,
                            style: pw.TextStyle(
                              font: charisFont,
                              fontSize: 12,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 6),
                  ],
                  if (englishText.isNotEmpty) ...[
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.SizedBox(
                          width: 80,
                          child: pw.Text(
                            'English:',
                            style: pw.TextStyle(
                              fontSize: 10,
                              font: charisFont,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Text(
                            '‘$englishText’',
                            style: pw.TextStyle(
                              font: charisFont,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Undinian_Glossing.pdf',
    );
  }

  static Future<void> generateDocumentPdf({
    String? title,
    String? content,
    String? plainTextContent,
    String? plainText,
    List<Map<String, String>>? entries,
    String? documentTitle,
  }) async {
    _log('generateDocumentPdf called.');
    final pdf = pw.Document();

    pw.Font? charisFont;
    try {
      final charisFontData = await rootBundle.load('assets/fonts/charisRegular.ttf');
      charisFont = pw.Font.ttf(charisFontData);
    } catch (_) {
      charisFont = pw.Font.helvetica();
    }

    final finalTitle = documentTitle ?? title;
    final finalContent = plainTextContent ?? plainText ?? content;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => [
          if (finalTitle != null && finalTitle.isNotEmpty) ...[
            pw.Text(
              finalTitle,
              style: pw.TextStyle(
                fontSize: 22,
                fontWeight: pw.FontWeight.bold,
                font: charisFont,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Container(height: 1.5, color: PdfColors.grey400),
            pw.SizedBox(height: 20),
          ],
          if (finalContent != null && finalContent.isNotEmpty)
            pw.Paragraph(
              text: finalContent,
              style: pw.TextStyle(font: charisFont, fontSize: 12),
            ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Undinian_Document.pdf',
    );
  }

  static Future<void> generateDictionaryPdf({
    List<dynamic>? entries,
    String? documentTitle,
    bool? printAll,
  }) async {
    _log('generateDictionaryPdf called with ${entries?.length ?? 0} entries (printAll: $printAll).');
    final pdf = pw.Document();

    pw.Font? charisFont;
    try {
      final charisFontData = await rootBundle.load('assets/fonts/charisRegular.ttf');
      charisFont = pw.Font.ttf(charisFontData);
    } catch (_) {
      charisFont = pw.Font.helvetica();
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => [
          pw.Text(
            (documentTitle != null && documentTitle.trim().isNotEmpty)
                ? documentTitle.trim()
                : 'Undinian Lexicon',
            style: pw.TextStyle(
              fontSize: 22,
              fontWeight: pw.FontWeight.bold,
              font: charisFont,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Container(height: 1.5, color: PdfColors.grey400),
          pw.SizedBox(height: 20),
          if (entries != null)
            ...entries.map((entry) {
              return pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 12),
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Text(
                  entry.toString(),
                  style: pw.TextStyle(font: charisFont, fontSize: 12),
                ),
              );
            }),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Undinian_Dictionary.pdf',
    );
  }
}