import 'package:flutter/material.dart';
import 'pdf_helper.dart';
import 'font_feature_helper.dart';

class GlossingView extends StatefulWidget {
  const GlossingView({super.key});

  @override
  State<GlossingView> createState() => _GlossingViewState();
}

class _GlossingRow {
  TextEditingController undinian = TextEditingController();
  TextEditingController ipa = TextEditingController();
  TextEditingController leipzig = TextEditingController();
  TextEditingController english = TextEditingController();
  
  Map<int, Color> undianianWordColors = {};
  Map<int, Color> ipaWordColors = {};
  Map<int, Color> leipzigWordColors = {};
  Map<int, Color> englishWordColors = {};

  void dispose() {
    undinian.dispose();
    ipa.dispose();
    leipzig.dispose();
    english.dispose();
  }
}

class _GlossingViewState extends State<GlossingView> {
  List<_GlossingRow> glossingRows = [_GlossingRow()];
  bool showLigatureTest = false;

  final List<String> _rowLabels = [
    'Undinian Text',
    'IPA Pronunciation',
    'Leipzig Notation',
    'English Translation',
  ];

  final List<String> _rowFonts = [
    'Undinian',
    'Charis',
    'Charis',
    'Charis',
  ];

  final List<Color> _colorPalette = [
    Colors.blue,
    Colors.red,
    Colors.green,
    Colors.orange,
    Colors.purple,
    Colors.pink,
    Colors.teal,
    Colors.indigo,
    Colors.cyan,
    Colors.lime,
    Colors.amber,
    Colors.grey,
  ];

  @override
  void initState() {
    super.initState();
    // Run comprehensive ligature debugging on startup
    Future.delayed(const Duration(milliseconds: 100), () {
      FontFeatureHelper.debugLigatureRendering();
      FontFeatureHelper.verifyLigatureSupport(context);
    });
  }

  void _showColorPicker(int rowIndex, int fieldIndex, int wordIndex) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Choose color for word'),
          content: SizedBox(
            width: double.maxFinite,
            child: GridView.builder(
              shrinkWrap: true,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: _colorPalette.length + 1,
              itemBuilder: (context, index) {
                if (index == _colorPalette.length) {
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _getColorMap(rowIndex, fieldIndex).remove(wordIndex);
                      });
                      Navigator.pop(context);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: Colors.grey.shade300, width: 1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Center(
                        child: Icon(Icons.close, color: Colors.red),
                      ),
                    ),
                  );
                }

                final color = _colorPalette[index];
                final colorMap = _getColorMap(rowIndex, fieldIndex);
                final isSelected = colorMap[wordIndex] == color;

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      colorMap[wordIndex] = color;
                    });
                    Navigator.pop(context);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: color,
                      border: isSelected
                          ? Border.all(color: Colors.black, width: 3)
                          : Border.all(color: Colors.grey.shade300, width: 1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: isSelected
                        ? const Center(
                            child: Icon(Icons.check, color: Colors.white),
                          )
                        : null,
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }

  Map<int, Color> _getColorMap(int rowIndex, int fieldIndex) {
    final row = glossingRows[rowIndex];
    switch (fieldIndex) {
      case 0:
        return row.undianianWordColors;
      case 1:
        return row.ipaWordColors;
      case 2:
        return row.leipzigWordColors;
      case 3:
        return row.englishWordColors;
      default:
        return {};
    }
  }

  Widget _buildTextField(
    int rowIndex,
    int fieldIndex,
    TextEditingController controller,
    String fontFamily,
  ) {
    final isUndinian = fontFamily == 'Undinian';
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Label
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _rowLabels[fieldIndex],
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.black54,
                  ),
                ),
                Text(
                  fontFamily,
                  style: const TextStyle(
                    fontSize: 9,
                    color: Colors.black38,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
            if (isUndinian)
              Tooltip(
                message: 'Undinian font with ligatures enabled',
                child: Icon(
                  Icons.info_outline,
                  size: 16,
                  color: Colors.blue.shade600,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),

        // Text input with ligature support
        // Note: TextField (EditableText) has limited support for OpenType features
        // Ligatures will show better in the rendered display below
        TextField(
          controller: controller,
          onChanged: (_) => setState(() {}),
          style: isUndinian
              ? TextStyle(
                  fontFamily: 'Undinian',
                  fontSize: 16,
                  fontFeatures: FontFeatureHelper.getUndianianFeatures(),
                )
              : TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 16,
                ),
          decoration: InputDecoration(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            hintText: 'Enter text...',
            hintStyle: TextStyle(
              color: Colors.grey.shade400,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12.0,
              vertical: 12.0,
            ),
          ),
          maxLines: null,
          minLines: 2,
        ),

        // Colored words display with ligature support
        const SizedBox(height: 10),
        _buildColoredWordsDisplay(rowIndex, fieldIndex, controller, fontFamily),
      ],
    );
  }

  Widget _buildColoredWordsDisplay(
    int rowIndex,
    int fieldIndex,
    TextEditingController controller,
    String fontFamily,
  ) {
    final text = controller.text;
    final words = text.split(' ').where((w) => w.isNotEmpty).toList();
    final colorMap = _getColorMap(rowIndex, fieldIndex);
    final isUndinian = fontFamily == 'Undinian';

    if (words.isEmpty || text.isEmpty) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: 8.0,
      runSpacing: 8.0,
      children: List.generate(words.length, (wordIndex) {
        final word = words[wordIndex];
        final color = colorMap[wordIndex];
        final hasColor = color != null;

        return GestureDetector(
          onTap: () {
            _showColorPicker(rowIndex, fieldIndex, wordIndex);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10.0,
              vertical: 6.0,
            ),
            decoration: BoxDecoration(
              color: hasColor ? color.withOpacity(0.2) : Colors.transparent,
              border: Border(
                bottom: BorderSide(
                  color: hasColor ? color : Colors.grey.shade300,
                  width: hasColor ? 3.0 : 1.0,
                ),
              ),
              borderRadius: BorderRadius.circular(4),
            ),
            child: isUndinian
                ? RichText(
                    text: TextSpan(
                      style: FontFeatureHelper.createUndianianTextStyle(
                        fontSize: 45, // 3x bigger for Undinian
                        color: hasColor ? color : Colors.black87,
                        fontWeight:
                            hasColor ? FontWeight.w600 : FontWeight.normal,
                      ),
                      text: word,
                    ),
                  )
                : Text(
                    word,
                    style: TextStyle(
                      fontFamily: fontFamily,
                      fontSize: 15,
                      color: hasColor ? color : Colors.black87,
                      fontWeight:
                          hasColor ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
          ),
        );
      }),
    );
  }

  void _addNewGlossingRow() {
    setState(() {
      glossingRows.add(_GlossingRow());
    });
  }

  void _removeGlossingRow(int index) {
    if (glossingRows.length > 1) {
      setState(() {
        glossingRows[index].dispose();
        glossingRows.removeAt(index);
      });
    }
  }

  Future<void> _exportToPdf() async {
    if (glossingRows.every((row) =>
        row.undinian.text.isEmpty &&
        row.ipa.text.isEmpty &&
        row.leipzig.text.isEmpty &&
        row.english.text.isEmpty)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter text before exporting to PDF'),
        ),
      );
      return;
    }

    try {
      await PdfHelper.generateGlossingPdf(
        glossingRows: glossingRows,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Glossing exported to PDF successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error exporting to PDF: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _clearAll() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear All'),
        content: const Text('Are you sure you want to clear all text and colors?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              setState(() {
                for (var row in glossingRows) {
                  row.dispose();
                }
                glossingRows = [_GlossingRow()];
              });
              Navigator.pop(ctx);
            },
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    for (var row in glossingRows) {
      row.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Linguistic Glossing Tool'),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        actions: [
          Tooltip(
            message: 'Export to PDF',
            child: IconButton(
              icon: const Icon(Icons.picture_as_pdf_rounded),
              onPressed: _exportToPdf,
            ),
          ),
          Tooltip(
            message: 'Clear all',
            child: IconButton(
              icon: const Icon(Icons.delete_sweep_rounded),
              onPressed: _clearAll,
            ),
          ),
        ],
      ),
      body: Container(
        color: Colors.white,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Undinian Linguistic Glossing',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Tap words to color them. Undinian font supports ligatures (consonant-vowel merging).',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.grey.shade600,
                    ),
              ),
              const SizedBox(height: 28),

              // Ligature test toggle
              ExpansionTile(
                title: const Text('Ligature Test & Debugging'),
                subtitle: const Text('Check if ligatures are rendering correctly'),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Type consonant-vowel pairs in the Undinian field below:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Examples: ba be bi bo bu ca ce ci co cu da de di do du',
                            style: TextStyle(
                              fontFamily: 'Undinian',
                              fontSize: 14,
                              fontFeatures: FontFeatureHelper.getUndianianFeatures(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        RichText(
                          text: TextSpan(
                            children: [
                              const TextSpan(
                                text: '✓ Ligatures working: ',
                                style: TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              TextSpan(
                                text: 'Each pair (ba, be, bi) appears as a SINGLE merged glyph',
                                style: TextStyle(color: Colors.green.shade700),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        RichText(
                          text: TextSpan(
                            children: [
                              const TextSpan(
                                text: '✗ Ligatures NOT working: ',
                                style: TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              TextSpan(
                                text:
                                    'Characters stay separate (2 chars visible per pair)',
                                style: TextStyle(color: Colors.red.shade700),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          '📋 Check the Flutter console (bottom of IDE) for detailed diagnostic information.',
                          style: TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: Colors.blue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),

              // Dynamic glossing rows
              ...List.generate(glossingRows.length, (rowIndex) {
                final row = glossingRows[rowIndex];
                return Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16.0),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: Colors.grey.shade300, width: 1.5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Row header
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Translation Set ${rowIndex + 1}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              if (glossingRows.length > 1)
                                IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.red),
                                  onPressed: () => _removeGlossingRow(rowIndex),
                                  tooltip: 'Remove this row set',
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Undinian (with ligatures)
                          _buildTextField(rowIndex, 0, row.undinian, 'Undinian'),
                          const SizedBox(height: 20),

                          // IPA
                          _buildTextField(rowIndex, 1, row.ipa, 'Charis'),
                          const SizedBox(height: 20),

                          // Leipzig
                          _buildTextField(rowIndex, 2, row.leipzig, 'Charis'),
                          const SizedBox(height: 20),

                          // English
                          _buildTextField(rowIndex, 3, row.english, 'Charis'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                );
              }),

              // Add new row button
              Center(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Add Translation Set'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade600,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                  onPressed: _addNewGlossingRow,
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
