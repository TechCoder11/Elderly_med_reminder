import 'package:flutter/material.dart';
import '../models/medicine.dart';

class MedicineTile extends StatelessWidget {
  final Medicine medicine;

  const MedicineTile({super.key, required this.medicine});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 3,
      child: ListTile(
        title: Text(
          medicine.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
            '${medicine.dose} • ${medicine.frequency}\nDays: ${medicine.days}\nContact: ${medicine.phone}'),
        leading: const Icon(Icons.medication, color: Colors.teal),
      ),
    );
  }
}
