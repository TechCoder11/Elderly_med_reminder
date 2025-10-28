import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart' show rootBundle;

class InteractionPrediction {
  final double probability; // 0.0 - 1.0
  final String explanation;
  final bool exactMatch;
  /// Supporting local examples (medicines, description, severity)
  final List<Map<String, String>> supportingExamples;

  InteractionPrediction({
    required this.probability,
    required this.explanation,
    this.exactMatch = false,
    this.supportingExamples = const [],
  });
}

class InteractionService {
  InteractionService._private();

  static final InteractionService instance = InteractionService._private();

  bool _initialized = false;

  // Raw interactions from the JSON dataset
  late final List<Map<String, dynamic>> _interactions;

  // Token counts in positive and negative samples
  final Map<String, int> _posCount = {}; // token -> count in positive samples
  final Map<String, int> _negCount = {}; // token -> count in negative samples

  int _posSamples = 0;
  int _negSamples = 0;

  // Load and train the very small model
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      final jsonString = await rootBundle.loadString('assets/local_interactions.json');
      final List data = jsonDecode(jsonString) as List;
      _interactions = data.cast<Map<String, dynamic>>();

      // Gather unique medicine names from positives
      final Set<String> medNames = {};
      final List<List<String>> positivePairs = [];

      for (var item in _interactions) {
        final meds = (item['medicines'] as List).map((e) => e.toString().toLowerCase()).toList();
        if (meds.length >= 2) {
          positivePairs.add(meds);
          medNames.addAll(meds);
        }
      }

      _posSamples = positivePairs.length;

      // Build a negative sample set by pairing distinct meds that are NOT in a
      // positive pair (sampled). This gives the classifier some negative examples.
      final List<String> medList = medNames.toList();
      final Set<String> positiveLookup = positivePairs
          .map((p) => p..sort())
          .map((p) => p.join('|'))
          .toSet();

      final List<List<String>> negativePairs = [];
      final rnd = Random(42);
      final int targetNegSamples = max(positivePairs.length, 50);

      // Generate random pairs
      while (negativePairs.length < targetNegSamples && medList.length >= 2) {
        final a = medList[rnd.nextInt(medList.length)];
        var b = medList[rnd.nextInt(medList.length)];
        if (a == b) continue;
        final pair = [a, b]..sort();
        final key = pair.join('|');
        if (positiveLookup.contains(key)) continue;
        if (negativePairs.any((p) => (p..sort()).join('|') == key)) continue;
        negativePairs.add(pair);
      }

      _negSamples = negativePairs.length;

      // Count tokens in positives
      for (var pair in positivePairs) {
        final tokens = _tokenizePair(pair[0], pair[1]);
        final used = <String>{};
        for (var t in tokens) {
          if (used.contains(t)) continue;
          _posCount[t] = (_posCount[t] ?? 0) + 1;
          used.add(t);
        }
      }

      // Count tokens in negatives
      for (var pair in negativePairs) {
        final tokens = _tokenizePair(pair[0], pair[1]);
        final used = <String>{};
        for (var t in tokens) {
          if (used.contains(t)) continue;
          _negCount[t] = (_negCount[t] ?? 0) + 1;
          used.add(t);
        }
      }

      _initialized = true;
    } catch (e) {
      // If initialization fails, keep _initialized as false; consumers should
      // handle null/absent results gracefully.
      _interactions = [];
      _initialized = true; // mark true to avoid retry storms
    }
  }

  List<String> _tokenize(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp(r"[^a-z0-9 ]+"), ' ')
        .split(RegExp(r"\s+"))
        .where((t) => t.isNotEmpty)
        .toList();
  }

  List<String> _tokenizePair(String a, String b) {
    final tokens = <String>[];
    tokens.addAll(_tokenize(a));
    tokens.addAll(_tokenize(b));
    return tokens;
  }

  double _sigmoid(double x) => 1 / (1 + exp(-x));

  /// Check exact local DB for known interaction. Returns the interaction
  /// description if found, otherwise null.
  String? findExactLocalInteraction(String med1, String med2) {
    final a = med1.toLowerCase().trim();
    final b = med2.toLowerCase().trim();
    for (var item in _interactions) {
      final meds = (item['medicines'] as List).map((e) => e.toString().toLowerCase()).toList();
      if (meds.contains(a) && meds.contains(b)) {
        final desc = item['description'] ?? 'Interaction found.';
        final sev = item['severity'] ?? 'Unknown';
        return '$desc\nSeverity: $sev';
      }
    }
    return null;
  }

  /// Find supporting local examples sorted by token overlap with the query
  List<Map<String, String>> _findSupportingExamples(String med1, String med2,
      {int limit = 3}) {
    final queryTokens = _tokenizePair(med1, med2).toSet();
    final List<MapEntry<Map<String, dynamic>, int>> scored = [];

    for (var item in _interactions) {
      final meds = (item['medicines'] as List).map((e) => e.toString().toLowerCase()).toList();
      final medsText = meds.join(' ');
      final itemTokens = _tokenize(medsText).toSet();
      final overlap = queryTokens.intersection(itemTokens).length;
      if (overlap > 0) {
        scored.add(MapEntry(item, overlap));
      }
    }

    scored.sort((a, b) => b.value.compareTo(a.value));

    final results = <Map<String, String>>[];
    for (var entry in scored.take(limit)) {
      final item = entry.key;
      results.add({
        'medicines': (item['medicines'] as List).join(', '),
        'description': (item['description'] ?? '').toString(),
        'severity': (item['severity'] ?? 'Unknown').toString(),
      });
    }
    return results;
  }

  /// Predicts the probability of interaction between med1 and med2 using the
  /// tiny token-count log-odds model. Returns an [InteractionPrediction]. If
  /// the service wasn't initialized properly, returns a low-confidence result.
  InteractionPrediction predict(String med1, String med2) {
    if (!_initialized) {
      return InteractionPrediction(
        probability: 0.01,
        explanation: 'Model not initialized. Unable to provide ML prediction.',
      );
    }

    final tokens = _tokenizePair(med1, med2).toSet().toList();
    if (tokens.isEmpty) {
      return InteractionPrediction(
        probability: 0.01,
        explanation: 'No tokens extracted from medicine names.',
      );
    }

    // Prior log-odds
    final priorPos = (_posSamples + 1) / (_posSamples + _negSamples + 2);
    double logOdds = log(priorPos / (1 - priorPos));

    // For each token, compute log-likelihood ratio and add to log-odds
    final List<MapEntry<String, double>> tokenContribs = [];
    for (var t in tokens) {
      final pos = (_posCount[t] ?? 0) + 1; // Laplace
      final neg = (_negCount[t] ?? 0) + 1;
      final posRate = pos / (_posSamples + 2);
      final negRate = neg / (_negSamples + 2);
      final contrib = log(posRate / negRate);
      tokenContribs.add(MapEntry(t, contrib));
      logOdds += contrib;
    }

    final prob = _sigmoid(logOdds).clamp(0.0, 1.0);

    // Sort top contributors for explanation
    tokenContribs.sort((a, b) => b.value.compareTo(a.value));
    final top = tokenContribs.take(5).map((e) => '${e.key} (${e.value.toStringAsFixed(2)})').join(', ');

    final explanation = 'ML prediction probability ${(prob * 100).toStringAsFixed(1)}%\nTop token contributions: $top';

    // Find if there's an exact local match
    final exact = findExactLocalInteraction(med1, med2) != null;

    // Find supporting local examples for explanation
    final supports = _findSupportingExamples(med1, med2, limit: 4);

    return InteractionPrediction(
      probability: prob,
      explanation: explanation,
      exactMatch: exact,
      supportingExamples: supports,
    );
  }
}
