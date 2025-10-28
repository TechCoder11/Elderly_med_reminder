import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart' show rootBundle;
import '../services/interaction_service.dart';

class CheckInteractionScreen extends StatefulWidget {
  const CheckInteractionScreen({super.key});

  @override
  State<CheckInteractionScreen> createState() => _CheckInteractionScreenState();
}

class _CheckInteractionScreenState extends State<CheckInteractionScreen> {
  final TextEditingController _firstMedCtrl = TextEditingController();
  final TextEditingController _secondMedCtrl = TextEditingController();

  InteractionPrediction? _lastPrediction;
  String _mainResult = '';

  @override
  void initState() {
    super.initState();
    // Initialize the on-device predictor. When initialization completes
    // we call setState to ensure UI will show ML predictions (if any).
    InteractionService.instance.initialize().then((_) {
      if (!mounted) return;
      setState(() {});
    });
  }

  // ----------- RXCUI LOOKUP ------------
  Future<String?> _getRxCui(String medName) async {
    final uri = Uri.parse(
        'https://rxnav.nlm.nih.gov/REST/rxcui.json?name=${Uri.encodeComponent(medName)}');
    try {
      final res = await http.get(uri);
      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        final group = data['idGroup'];
        if (group == null) return null;

        // Try rxnormId first
        if (group['rxnormId'] != null && group['rxnormId'].isNotEmpty) {
          return group['rxnormId'][0];
        }

        // Then try candidate array
        if (group['candidate'] != null && group['candidate'].isNotEmpty) {
          return group['candidate'][0]['rxcui'];
        }
      }
    } catch (e) {
      debugPrint('Error fetching RxCUI for $medName: $e');
    }
    return null;
  }

  // ----------- RXNORM INTERACTION API ------------
  Future<String> _getInteraction(String id1, String id2) async {
    final url = Uri.parse(
        'https://rxnav.nlm.nih.gov/REST/interaction/list.json?rxcuis=$id1+$id2');
    try {
      final res = await http.get(url);
      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        final groups = data['fullInteractionTypeGroup'];
        if (groups != null && groups.isNotEmpty) {
          final interactions = groups[0]['fullInteractionType'];
          if (interactions != null && interactions.isNotEmpty) {
            final pair = interactions[0]['interactionPair'][0];
            final description = pair['description'] ?? 'No details found.';
            final severity = pair['severity'] ?? 'Unknown';
            return '⚠️ Interaction found (from RxNorm API)\n\n$description\n\nSeverity: $severity';
          }
        } else {
          return '✅ No interaction data found in RxNorm API.';
        }
      }
    } catch (e) {
      debugPrint('Error checking interaction: $e');
    }
    return '';
  }

  // ----------- LOCAL FALLBACK ------------
  Future<String> _checkLocalInteraction(String med1, String med2) async {
  try {
    final jsonString = await rootBundle.loadString('assets/local_interactions.json');
    final List interactions = jsonDecode(jsonString);

    for (var interaction in interactions) {
      final meds = (interaction['medicines'] as List)
          .map((e) => e.toString().toLowerCase())
          .toList();

      if (meds.contains(med1.toLowerCase()) && meds.contains(med2.toLowerCase())) {
        final desc = interaction['description'] ?? 'Interaction found.';
        final sev = interaction['severity'] ?? 'Unknown';
        return '⚠️ Interaction found (from local DB)\n\n$desc\n\nSeverity: $sev';
      }
    }

    return '✅ No major interaction found.';
  } catch (e) {
    return 'Error reading local data.';
  }
}


  // ----------- MAIN CHECK FUNCTION ------------
  Future<void> _checkInteraction() async {
    FocusScope.of(context).unfocus();
    final med1 = _firstMedCtrl.text.trim();
    final med2 = _secondMedCtrl.text.trim();

    if (med1.isEmpty || med2.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter both medicine names')),
      );
      return;
    }

  setState(() => _mainResult = 'Checking interaction...');

    final id1 = await _getRxCui(med1);
    final id2 = await _getRxCui(med2);

    if (id1 == null || id2 == null) {
      setState(() {
        _mainResult =
            '⚠️ Could not find one or both medicines in RxNorm database.\n\nChecking local database...';
      });
      final localResult = await _checkLocalInteraction(med1, med2);
      final pred = InteractionService.instance.predict(med1, med2);
      setState(() {
        _mainResult = localResult;
        _lastPrediction = pred;
      });
      return;
    }

    final apiResult = await _getInteraction(id1, id2);
    if (apiResult.isNotEmpty) {
      // Show API result and augment with ML prediction (structured)
      final pred = InteractionService.instance.predict(med1, med2);
      setState(() {
        _mainResult = apiResult;
        _lastPrediction = pred;
      });
    } else {
      final localResult = await _checkLocalInteraction(med1, med2);
      final pred = InteractionService.instance.predict(med1, med2);
      setState(() {
        _mainResult = localResult;
        _lastPrediction = pred;
      });
    }
  }

  // ----------- UI ------------
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _firstMedCtrl,
            decoration: const InputDecoration(
              labelText: 'First Medicine',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _secondMedCtrl,
            decoration: const InputDecoration(
              labelText: 'Second Medicine',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _checkInteraction,
            icon: const Icon(Icons.search),
            label: const Text('Check Interaction'),
          ),
          const SizedBox(height: 20),
          if (_mainResult.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blueGrey.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _mainResult,
                style: const TextStyle(fontSize: 16),
              ),
            ),

          const SizedBox(height: 12),

          // ML Explanation Card
          if (_lastPrediction != null)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  )
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.analytics, color: Colors.teal),
                      const SizedBox(width: 8),
                      Text(
                        'ML explanation — ${( _lastPrediction!.probability * 100).toStringAsFixed(1)}% chance',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _lastPrediction!.explanation,
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  if (_lastPrediction!.exactMatch)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Exact local interaction found',
                        style: TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  if (_lastPrediction!.supportingExamples.isNotEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 10),
                        const Text('Supporting local examples:',
                            style: TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 14)),
                        const SizedBox(height: 6),
                        ..._lastPrediction!.supportingExamples.map((e) => Padding(
                              padding: const EdgeInsets.symmetric(
                                  vertical: 6, horizontal: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    e['medicines'] ?? '',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(e['description'] ?? ''),
                                  const SizedBox(height: 4),
                                  Text('Severity: ${e['severity'] ?? 'Unknown'}',
                                      style: const TextStyle(
                                          fontStyle: FontStyle.italic,
                                          color: Colors.black54)),
                                ],
                              ),
                            ))
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
