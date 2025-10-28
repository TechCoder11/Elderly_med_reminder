import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/medicine.dart';
import '../screens/add_medicine_screen.dart';
import '../screens/check_interaction_screen.dart';
import '../screens/reminder_screen.dart';
import '../screens/settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  List<Medicine> medicines = [];

  final SupabaseClient supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _fetchMedicines();
  }

  void _onTabTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  // Add Medicine
  void _addMedicine(Medicine medicine) async {
    // Add temporarily to show immediately
    setState(() {
      medicines.add(
        Medicine.temp(
          name: medicine.name,
          dose: medicine.dose,
          frequency: medicine.frequency,
          days: medicine.days,
          phone: medicine.phone,
        ),
      );
    });

    try {
      final data = await supabase
          .from('medicines')
          .insert(medicine.toMap())
          .select();

      final insertedMed = Medicine.fromMap(data[0]);

      setState(() {
        final tempIndex = medicines.indexWhere((m) => m.id == medicine.id);
        if (tempIndex != -1) {
          medicines[tempIndex] = insertedMed;
        }
      });

      print('Medicine added successfully: ${insertedMed.id}');
    } catch (e) {
      print('Error adding medicine: $e');
    }
  }

  // Fetch Medicines
  Future<void> _fetchMedicines() async {
    try {
      final fetchedData = await supabase
          .from('medicines')
          .select()
          .order('inserted_at', ascending: true);

      setState(() {
        medicines = (fetchedData as List<dynamic>)
            .map((item) => Medicine.fromMap(item))
            .toList();
      });
    } catch (e) {
      print('Error fetching medicines: $e');
    }
  }

  // Edit Medicine
  void _editMedicine(int index) {
    final med = medicines[index];
    final nameController = TextEditingController(text: med.name);
    final doseController = TextEditingController(text: med.dose);
    final freqController = TextEditingController(text: med.frequency);
    final daysController = TextEditingController(text: med.days.toString());
    final phoneController = TextEditingController(text: med.phone);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Edit Medicine"),
        content: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              TextField(
                controller: doseController,
                decoration: const InputDecoration(labelText: 'Dose'),
              ),
              TextField(
                controller: freqController,
                decoration: const InputDecoration(labelText: 'Frequency'),
              ),
              TextField(
                controller: daysController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Days'),
              ),
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              final updatedMed = Medicine(
                id: med.id,
                name: nameController.text,
                dose: doseController.text,
                frequency: freqController.text,
                days: int.tryParse(daysController.text) ?? 0,
                phone: phoneController.text,
              );

              setState(() {
                medicines[index] = updatedMed;
              });

              try {
                final id = med.id;
                if (id == null) {
                  print('Cannot update medicine: id is null');
                } else {
                  await supabase
                      .from('medicines')
                      .update(updatedMed.toMap())
                      .eq('id', id);
                  print('Medicine updated successfully: $id');
                }
              } catch (e) {
                print('Error updating medicine: $e');
              }

              Navigator.pop(context);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  // Delete Medicine
  void _deleteMedicine(int index) async {
    final med = medicines[index];

    setState(() {
      medicines.removeAt(index);
    });

    try {
      final id = med.id;
      if (id == null) {
        print('Cannot delete medicine: id is null');
      } else {
        await supabase.from('medicines').delete().eq('id', id);
        print('Medicine deleted successfully: $id');
      }
    } catch (e) {
      print('Error deleting medicine: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      _buildMedicineListScreen(),
      CheckInteractionScreen(),
      ReminderScreen(medicines: medicines), // ✅ Fixed constructor
      SettingsScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Elderly Med Reminder'),
        centerTitle: true,
      ),
      body: screens[_selectedIndex],
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AddMedicineScreen()),
                );
                if (result != null && result is Medicine) {
                  _addMedicine(result);
                }
              },
              child: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onTabTapped,
        selectedItemColor: Colors.teal,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.list_alt),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.medical_information),
            label: 'Interactions',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.alarm), label: 'Reminders'),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }

  // Medicine List Screen with "All Medicines" button
  Widget _buildMedicineListScreen() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'All Medicines',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ElevatedButton(
                onPressed: _fetchMedicines,
                child: const Text('Refresh'),
              ),
            ],
          ),
        ),
        Expanded(
          child: medicines.isEmpty
              ? const Center(
                  child: Text(
                    'No medicines added yet.\nTap + to add new.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                )
              : ListView.builder(
                  itemCount: medicines.length,
                  itemBuilder: (context, index) {
                    final med = medicines[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    med.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Dose: ${med.dose}\nFrequency: ${med.frequency}\nDays: ${med.days}\nPhone: ${med.phone}',
                                    style: const TextStyle(
                                      color: Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.edit,
                                    color: Colors.blueAccent,
                                  ),
                                  onPressed: () => _editMedicine(index),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.redAccent,
                                  ),
                                  onPressed: () => _deleteMedicine(index),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}