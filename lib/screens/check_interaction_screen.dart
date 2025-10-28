import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart' show rootBundle;

class CheckInteractionScreen extends StatefulWidget {
  const CheckInteractionScreen({super.key});

  @override
  State<CheckInteractionScreen> createState() => _CheckInteractionScreenState();
}

class _CheckInteractionScreenState extends State<CheckInteractionScreen> {
  final TextEditingController _firstMedCtrl = TextEditingController();
  final TextEditingController _secondMedCtrl = TextEditingController();

  String _result = '';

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

    setState(() => _result = 'Checking interaction...');

    final id1 = await _getRxCui(med1);
    final id2 = await _getRxCui(med2);

    if (id1 == null || id2 == null) {
      setState(() {
        _result =
            '⚠️ Could not find one or both medicines in RxNorm database.\n\nChecking local database...';
      });
      final localResult = await _checkLocalInteraction(med1, med2);
      setState(() => _result = localResult);
      return;
    }

    final apiResult = await _getInteraction(id1, id2);
    if (apiResult.isNotEmpty) {
      setState(() => _result = apiResult);
    } else {
      final localResult = await _checkLocalInteraction(med1, med2);
      setState(() => _result = localResult);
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
          if (_result.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blueGrey.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _result,
                style: const TextStyle(fontSize: 16),
              ),
            ),
        ],
      ),
    );
  }
}
