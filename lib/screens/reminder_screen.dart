import '../models/medicine.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:audioplayers/audioplayers.dart';
import '../services/notification_service.dart';
import '../services/sms_service.dart';
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';

class ReminderScreen extends StatefulWidget {
  final List<Medicine> medicines;
  const ReminderScreen({super.key, required this.medicines});

  @override
  State<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends State<ReminderScreen> {
  final SmsService _smsService = SmsService();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final SupabaseClient supabase = Supabase.instance.client;

  TimeOfDay? _selectedTime;
  Medicine? _selectedMedicine;
  List<Map<String, dynamic>> _scheduledReminders = [];

  @override
  void initState() {
    super.initState();
    _requestPermissions();
    _fetchRemindersFromDB();
  }

  Future<void> _requestPermissions() async {
    // SMS permissions are not needed with url_launcher approach
    return;
  }

  Future<void> _fetchRemindersFromDB() async {
    try {
      final data = await supabase.from('reminders').select();
      setState(() {
        _scheduledReminders = List<Map<String, dynamic>>.from(data);
      });
    } catch (e) {
      // Handle error, perhaps show a snackbar
      print('Error fetching reminders: $e');
    }
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time != null) {
      setState(() {
        _selectedTime = time;
      });
    }
  }

  Future<void> _scheduleReminder() async {
    if (_selectedMedicine == null || _selectedTime == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Fill all fields')));
      return;
    }

    final now = DateTime.now();
    final scheduledTime = DateTime(
      now.year,
      now.month,
      now.day,
      _selectedTime!.hour,
      _selectedTime!.minute,
    );

    // Local notification
    await NotificationService.instance.scheduleDailyNotification(
      id: scheduledTime.hashCode,
      title: 'Medicine Reminder',
      body: 'Time to take ${_selectedMedicine!.name}',
      time: scheduledTime,
    );

    // SMS to parent
    await _smsService.sendSms(
      phoneNumber: _selectedMedicine!.phone,
      message:
          'Alarm set for ${_selectedMedicine!.name} at ${_selectedTime!.format(context)}.',
    );

    // Toast confirmation
    Fluttertoast.showToast(
      msg: "Successfully Scheduled",
      backgroundColor: Colors.green,
      textColor: Colors.white,
    );

    // Add to Supabase
    try {
      final data = await supabase.from('reminders').insert({
        'medicine': _selectedMedicine!.name,
        'phone': _selectedMedicine!.phone,
        'time': _selectedTime!.format(context),
        'datetime': scheduledTime.toIso8601String(),
      }).select();
      setState(() {
        _scheduledReminders.add(data[0]);
      });
    } catch (e) {
      print('Error inserting reminder: $e');
    }

    // Schedule actual alarm sound
    _scheduleActualAlarm(scheduledTime, _selectedMedicine!.name);
  }

  void _scheduleActualAlarm(DateTime scheduledTime, String medicineName) {
    final now = DateTime.now();
    final duration = scheduledTime.difference(now);
    if (duration.isNegative) return;

    Timer(duration, () async {
      await _playRepeatingAlarm();
      _showAlarmDialog(medicineName);
    });
  }

  Future<void> _playRepeatingAlarm() async {
    await _audioPlayer.setReleaseMode(ReleaseMode.loop);
    await _audioPlayer.play(AssetSource('audio/alarm.mp3'));
  }

  void _stopAlarm() {
    _audioPlayer.stop();
  }

  void _showAlarmDialog(String medicineName) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text("Medicine Reminder"),
        content: Text("This is time to take $medicineName."),
        actions: [
          TextButton(
            onPressed: () {
              _stopAlarm();
              Navigator.pop(context);
            },
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  void _deleteReminder(int index) async {
    final reminder = _scheduledReminders[index];
    try {
      await supabase.from('reminders').delete().eq('id', reminder['id']);
      setState(() {
        _scheduledReminders.removeAt(index);
      });
    } catch (e) {
      print('Error deleting reminder: $e');
    }
  }

  void _editReminder(int index) async {
    final reminder = _scheduledReminders[index];
    final newTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (newTime != null) {
      try {
        await supabase
            .from('reminders')
            .update({'time': newTime.format(context)})
            .eq('id', reminder['id']);
        setState(() {
          _scheduledReminders[index]['time'] = newTime.format(context);
        });
      } catch (e) {
        print('Error updating reminder: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Set Medicine Reminder')),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            // Medicine Dropdown
            DropdownButtonFormField<Medicine>(
              value: _selectedMedicine,
              decoration: const InputDecoration(
                labelText: 'Select Medicine',
                border: OutlineInputBorder(),
              ),
              items: widget.medicines
                  .map(
                    (medicine) => DropdownMenuItem(
                      value: medicine,
                      child: Text(medicine.name),
                    ),
                  )
                  .toList(),
              onChanged: (medicine) {
                setState(() {
                  _selectedMedicine = medicine;
                });
              },
            ),
            const SizedBox(height: 15),

            // Parent phone display
            Row(
              children: [
                const Text(
                  'Parent Phone: ',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  _selectedMedicine?.phone ?? 'Select medicine first',
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 15),

            // Time Picker
            Row(
              children: [
                Text(
                  _selectedTime == null
                      ? 'Select Time'
                      : 'Selected: ${_selectedTime!.format(context)}',
                  style: const TextStyle(fontSize: 16),
                ),
                const Spacer(),
                ElevatedButton(
                  onPressed: _pickTime,
                  child: const Text('Pick Time'),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Schedule Reminder button
            ElevatedButton(
              onPressed: _scheduleReminder,
              child: const Text('Schedule Reminder'),
            ),

            const SizedBox(height: 20),

            // Scheduled reminders list
            Expanded(
              child: ListView.builder(
                itemCount: _scheduledReminders.length,
                itemBuilder: (context, index) {
                  final reminder = _scheduledReminders[index];
                  return Card(
                    child: ListTile(
                      title: Text(
                        "${reminder['medicine']} - ${reminder['time']}",
                      ),
                      subtitle: Text("Parent: ${reminder['phone']}"),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit, color: Colors.blue),
                            onPressed: () => _editReminder(index),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _deleteReminder(index),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}