class UndinianGenerator {
  static const Map<String, String> consonantMap = {
    'p': 'b', 'b': 'p', 't': 'k', 'd': 't', 'c': 'd', 'k': 'd',
    'g': 'n', 'f': 'ʃ', 'v': 'ʁ', 's': 'z', 'x': 's', 'l': 'ʎ',
    'r': 's', 'm': 'm', 'n': 'n',
  };

  static const Map<String, String> vowelMap = {
    'a': 'o', 'e': 'ɛ', 'i': 'u', 'o': 'e', 'u': 'a',
  };

  static const Map<String, String> diphthongMap = {
    'ae': 'ø', 'oe': 'œ̃', 'au': 'ɑ̃', 'eu': 'ɛ', 'oi': 'ɔ', 'om': 'ɔ',
  };

  static const List<String> allUndianVowels = [
    'o', 'ɛ', 'u', 'e', 'a', 'ø', 'œ̃', 'ɑ̃', 'ɔ'
  ];
  static const List<String> undianConsonants = [
    'b', 'p', 'k', 't', 'd', 'n', 'ʃ', 'ʁ', 'z', 's', 'ʎ', 'm'
  ];
  static const List<String> allowedNounFinals = ['n', 'm', 's', 'ʁ'];

  static const List<String> harshConcepts = [
    'attack', 'fight', 'kill', 'smash', 'harm', 'angry', 'hurt', 'curse', 
    'wound', 'strike', 'hit', 'break', 'destroy', 'hate', 'pain', 'suffer'
  ];

  static const List<String> latinPrefixes = [
    'de', 'con', 'ex', 'in', 'ob', 'sub', 'ad', 'dis', 'per'
  ];

  static int _generateSeed(String word) {
    int hash = 0;
    for (int i = 0; i < word.length; i++) {
      hash = word.codeUnitAt(i) + ((hash << 5) - hash);
    }
    return hash.abs();
  }

  static String stripLatinPrefixes(String latin) {
    for (var prefix in latinPrefixes) {
      if (latin.startsWith(prefix) && latin.length > prefix.length + 2) {
        return latin.substring(prefix.length);
      }
    }
    return latin;
  }

  static bool isVowel(String p) => allUndianVowels.contains(p);
  static bool isConsonant(String p) => undianConsonants.contains(p);
  
  static bool isClusterComponent(String p) {
    return p == 'k' || p == 's' || p == 'z';
  }

  static bool areSimilarVowels(String a, String b) {
    if (a == b) return true;
    final List<Set<String>> groups = [
      {'e', 'ɛ'}, {'a', 'ɑ̃'}, {'ø', 'œ̃'}, {'o', 'ɔ'}, {'u'},
    ];
    for (var group in groups) {
      if (group.contains(a) && group.contains(b)) return true;
    }
    return false;
  }

  static String pickSafeVowel(String previous, int deterministicCounter) {
    List<String> valid = allUndianVowels.where((vowel) {
      return !areSimilarVowels(previous, vowel);
    }).toList();
    return valid[deterministicCounter % valid.length];
  }

  static String convertToUndinian({
    required String latin,
    required String english,
    required String wordType,
  }) {
    String rawLatin = latin.toLowerCase().trim();
    String processedLatin = stripLatinPrefixes(rawLatin);
    String cleanEnglish = english.toLowerCase().trim();
    
    bool hasLatinQ = rawLatin.contains('q');
    int seedValue = _generateSeed(processedLatin);
    int stepCounter = 0;

    List<String> phonemes = [];
    int i = 0;

    // Initial Substitution Pass
    while (i < processedLatin.length) {
      if (i + 1 < processedLatin.length) {
        String two = processedLatin.substring(i, i + 2);
        if (diphthongMap.containsKey(two)) {
          phonemes.add(diphthongMap[two]!);
          i += 2;
          continue;
        }
      }

      String char = processedLatin[i];
      if (char == 'q') {
        if (i + 1 < processedLatin.length && processedLatin[i + 1] == 'u') {
          phonemes.addAll(['k', 'o', 'z']);
          i += 2;
          continue;
        }
        phonemes.addAll(['k', 's']);
        i++;
        continue;
      }

      if (vowelMap.containsKey(char)) {
        phonemes.add(vowelMap[char]!);
      } else if (consonantMap.containsKey(char)) {
        phonemes.add(consonantMap[char]!);
      }
      i++;
    }

    bool isHarsh = harshConcepts.any((concept) => cleanEnglish.contains(concept));
    phonemes = alignSemanticTone(phonemes, isHarsh);

    // Dynamic Phonotactic Repair Pass Enforcing CV & Medial Cluster rules
    List<String> repaired = [];
    for (int idx = 0; idx < phonemes.length; idx++) {
      String current = phonemes[idx];
      stepCounter++;
      int currentSeed = seedValue + stepCounter;

      if (repaired.isEmpty) {
        repaired.add(current);
        continue;
      }

      String last = repaired.last;

      // Handle consecutive Vowels (Vowel Hiatus)
      if (isVowel(last) && isVowel(current)) {
        if (areSimilarVowels(last, current) || (last == 'ɛ' && current == 'a')) {
          repaired.add((currentSeed % 2 == 0) ? 'ʎ' : 'l');
        } else {
          repaired.add((currentSeed % 2 == 0) ? 'n' : 'm');
        }
        repaired.add(current);
        continue;
      }

      // Handle consecutive Consonants (Clusters)
      if (isConsonant(last) && isConsonant(current)) {
        // Look ahead to check if this forms our single legal medial cluster sequence
        bool isLegalMedialCluster = false;
        if (idx + 1 < phonemes.length && isVowel(phonemes[idx + 1])) {
          if ((last == 'k' && current == 's') || (last == 'k' && current == 'z')) {
            // It can ONLY be a legal medial cluster if it isn't at the absolute word start
            if (repaired.length >= 2 && isVowel(repaired[repaired.length - 2])) {
              isLegalMedialCluster = true;
            }
          }
        }

        if (isLegalMedialCluster) {
          // Rule: If Latin had 'q', steer towards 'ks', otherwise fallback/seed choice
          if (hasLatinQ) {
            repaired.removeLast();
            repaired.addAll(['k', 's']);
          } else {
            repaired.removeLast();
            repaired.addAll(['k', (currentSeed % 2 == 0) ? 'z' : 's']);
          }
        } else {
          // Banned Cluster: Break it apart by inserting a safe vowel to enforce CV structure
          repaired.add(pickSafeVowel(last, currentSeed));
        }
      }

      repaired.add(current);
    }

    // Syllable/Syllable structure cleanup
    repaired = enforceSyllableCap(repaired, 4);

    // Final cluster check: Ensure we don't end on a floating, incomplete cluster
    if (repaired.length >= 2) {
      String lastOne = repaired.last;
      String secondToLast = repaired[repaired.length - 2];
      if (isConsonant(secondToLast) && isConsonant(lastOne)) {
        repaired.add(pickSafeVowel(lastOne, seedValue + 9));
      }
    }

    if (wordType.toLowerCase().startsWith('verb')) {
      repaired = enforceVerbEnding(repaired, seedValue + 50, hasLatinQ);
    } else {
      repaired = enforceNounEnding(repaired, seedValue + 100, hasLatinQ);
    }

    return repaired.join();
  }

  static List<String> alignSemanticTone(List<String> phonemes, bool isHarsh) {
    List<String> aligned = [];
    for (String p in phonemes) {
      if (isHarsh) {
        if (p == 'ʎ' || p == 'l') aligned.add('k');
        else if (p == 'z' || p == 'ʒ') aligned.add('t');
        else if (p == 'm' || p == 'b') aligned.add('p');
        else aligned.add(p);
      } else {
        if (p == 'k') aligned.add('ʎ');
        else if (p == 't') aligned.add('z');
        else if (p == 'p') aligned.add('m');
        else aligned.add(p);
      }
    }
    return aligned;
  }

  static List<String> enforceSyllableCap(List<String> phonemes, int maxSyllables) {
    int currentSyllables = 0;
    List<String> truncated = [];
    for (String p in phonemes) {
      if (isVowel(p)) currentSyllables++;
      if (currentSyllables > maxSyllables) break;
      truncated.add(p);
    }
    return truncated.isNotEmpty ? truncated : phonemes;
  }

  static List<String> enforceVerbEnding(List<String> phonemes, int seed, bool hasLatinQ) {
    if (phonemes.isNotEmpty && isConsonant(phonemes.last)) {
      phonemes.add(pickSafeVowel(phonemes.last, seed + 1));
    }

    // Determine a safe single consonant suffix to avoid trailing clusters
    int index = seed % undianConsonants.length;
    String consonant = undianConsonants[index];
    int attempts = 0;

    while ((consonant == 'k' || consonant == 's' || consonant == 'z') && attempts < 10) {
      attempts++;
      consonant = undianConsonants[(index + attempts) % undianConsonants.length];
    }

    String vowel = ((seed + attempts) % 2 == 0) ? 'i' : 'u';
    phonemes.addAll([consonant, vowel]);
    return phonemes;
  }

  static List<String> enforceNounEnding(List<String> phonemes, int seed, bool hasLatinQ) {
    if (phonemes.isEmpty) return phonemes;

    // Nouns can end in a vowel or specific allowed single finals: n, m, s, ʁ
    bool useFinalConsonant = (seed % 2 == 0);

    if (!useFinalConsonant) {
      if (isConsonant(phonemes.last)) {
        phonemes.add(pickSafeVowel(phonemes.last, seed + 2));
      }
      return phonemes;
    }

    int finalIndex = (seed + 3) % allowedNounFinals.length;
    String finalConsonant = allowedNounFinals[finalIndex];

    if (isConsonant(phonemes.last)) {
      // If the word already ended in a consonant, we must split them up
      phonemes.add(pickSafeVowel(phonemes.last, seed + 4));
    }

    phonemes.add(finalConsonant);
    return phonemes;
  }
}
