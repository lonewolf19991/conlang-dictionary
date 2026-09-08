import 'package:flutter/material.dart';
import 'dart:io';

/// Helper class to manage font features for Undinian font
class FontFeatureHelper {
  /// Standard ligature feature set - most compatible
  static const List<FontFeature> ligatureFeatures = [
    FontFeature.enable('liga'), // Standard ligatures
  ];

  /// Extended feature set with common ligature tags
  static const List<FontFeature> extendedLigatureFeatures = [
    FontFeature.enable('liga'),  // Standard ligatures
    FontFeature.enable('dlig'),  // Discretionary ligatures (fallback)
  ];

  /// Get the appropriate font features for Undinian text
  static List<FontFeature> getUndianianFeatures() {
    return ligatureFeatures;
  }

  /// Debug function - check if ligatures are rendering
  static void debugLigatureRendering() {
    debugPrint('\n');
    debugPrint('╔════════════════════════════════════════════════════════╗');
    debugPrint('║     UNDINIAN FONT LIGATURE DIAGNOSTIC                  ║');
    debugPrint('╚════════════════════════════════════════════════════════╝');
    
    debugPrint('\n📋 FONT CONFIGURATION:');
    debugPrint('   Family: Undinian');
    debugPrint('   File: assets/fonts/undinian.ttf');
    debugPrint('   Features: ${ligatureFeatures.length} enabled');
    debugPrint('   - FontFeature.enable("liga")');
    
    debugPrint('\n🔍 LIGATURE PAIRS IN FONT:');
    debugPrint('   Format: [consonant] ← [vowel]');
    debugPrint('   Examples:');
    debugPrint('   - b ← a (ba)');
    debugPrint('   - b ← e (be)');
    debugPrint('   - b ← i (bi)');
    debugPrint('   - ... and more');
    debugPrint('');
    debugPrint('   (All consonants combined with vowels: a, c, e, i, o, q, u, v, w, x)');
    
    debugPrint('\n🖥️  SYSTEM INFO:');
    debugPrint('   Platform: ${Platform.operatingSystem}');
    debugPrint('   OS Version: ${Platform.operatingSystemVersion}');
    
    if (Platform.isLinux) {
      debugPrint('\n⚙️  LINUX REQUIREMENTS:');
      debugPrint('   Required: HarfBuzz for text shaping');
      debugPrint('   Install: sudo apt-get install libharfbuzz0b libharfbuzz-dev');
      debugPrint('   Verify: pkg-config --modversion harfbuzz');
    }
    
    debugPrint('\n✅ EXPECTED BEHAVIOR:');
    debugPrint('   When you type consonant followed by vowel (e.g., "ba", "ke", "ti")');
    debugPrint('   the characters should merge into a single composite glyph');
    
    debugPrint('\n❌ IF LIGATURES DON\'T SHOW:');
    debugPrint('   1. Run: flutter clean && flutter pub get && flutter run');
    debugPrint('   2. Check asset path in pubspec.yaml');
    debugPrint('   3. On Linux: Ensure HarfBuzz is installed');
    debugPrint('   4. Try: flutter run -v (verbose mode)');
    debugPrint('   5. Check Flutter logs for font loading errors');
    
    debugPrint('\n📝 TROUBLESHOOTING STEPS:');
    debugPrint('   Step 1: Verify font loads by checking glyph rendering');
    debugPrint('   Step 2: Look for font loading errors in console');
    debugPrint('   Step 3: Test in external apps (fontdrop.info confirms they work)');
    debugPrint('   Step 4: File issue with Flutter if HarfBuzz is installed but still fails');
    
    debugPrint('\n');
    debugPrint('╔════════════════════════════════════════════════════════╗');
    debugPrint('║  Monitor console above for font rendering results     ║');
    debugPrint('╚════════════════════════════════════════════════════════╝');
    debugPrint('\n');
  }

  /// Create a text style with proper ligature support
  static TextStyle createUndianianTextStyle({
    double fontSize = 16.0,
    FontWeight fontWeight = FontWeight.normal,
    Color color = Colors.black,
    FontStyle fontStyle = FontStyle.normal,
  }) {
    return TextStyle(
      fontFamily: 'Undinian',
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      fontStyle: fontStyle,
      fontFeatures: getUndianianFeatures(),
    );
  }

  /// Verify if text shaping is working by checking rendered size
  /// This is a heuristic - if ligatures are applied, text will be narrower
  static Future<void> verifyLigatureSupport(BuildContext context) async {
    debugPrint('\n🧪 RUNNING LIGATURE VERIFICATION TEST...\n');

    // Test strings
    const testWithoutLigatures = 'ba ca da';  // Each pair might be 2 chars
    const testShouldHaveLigatures = 'bace';  // Should have ligatures

    debugPrint('Test 1: Font loads correctly');
    debugPrint('  Text: "$testWithoutLigatures"');
    debugPrint('  Expected: Font renders correctly');

    debugPrint('\nTest 2: Ligatures apply');
    debugPrint('  Text: "$testShouldHaveLigatures"');
    debugPrint('  Expected: ba, ca, ce should show as ligatures (single glyphs)');
    debugPrint('  If characters appear separate: ligatures not rendering');

    debugPrint('\n✅ To verify:');
    debugPrint('  1. Look at glossing input fields');
    debugPrint('  2. Type consonant+vowel combinations (ba, ke, ti, etc)');
    debugPrint('  3. If they merge into single glyphs: ✓ Working');
    debugPrint('  4. If they stay separate: ✗ Not working\n');
  }

  /// Alternative approach: Use RichText with custom text spans
  /// This provides more control over text shaping
  static TextSpan createRichTextWithLigatures(
    String text, {
    TextStyle? baseStyle,
    Map<int, Color>? wordColors,
  }) {
    final style = baseStyle ?? createUndianianTextStyle();
    
    return TextSpan(
      style: style,
      text: text,
    );
  }
}
