import 'package:flutter/material.dart';
import '../models/medicine.dart';
import '../widgets/medicine_tile.dart';

class MedicineListScreen extends StatelessWidget {
  final List<Medicine> medicines;

  const MedicineListScreen({super.key, required this.medicines});

  @override
  Widget build(BuildContext context) {
    if (medicines.isEmpty) {
      return const Center(
        child: Text(
          'No medicines added yet.\nTap + to add new.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, color: Colors.grey),
        ),
      );
    }

    return ListView.builder(
      itemCount: medicines.length,
      itemBuilder: (context, index) {
        final med = medicines[index];
        return MedicineTile(medicine: med);
      },
    );
  }
}