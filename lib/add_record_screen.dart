import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'notification_helper.dart';

class AddRecordScreen extends StatefulWidget {
  final String enteredBy;
  const AddRecordScreen({super.key, required this.enteredBy});

  @override
  State<AddRecordScreen> createState() => _AddRecordScreenState();
}

class _AddRecordScreenState extends State<AddRecordScreen> {
  int _currentStep = 1;
  bool _isLoading = false;

  // Step 1 Controllers
  final _locationController = TextEditingController();
  final _systemController = TextEditingController();
  final _ownerController = TextEditingController();

  // Step 2 Data
  DateTime? _startDate;
  DateTime? _endDate;
  DateTime? _pm1Date;
  List<String> _pmDates = [];

  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  // Helper to pick a date
  Future<void> _pickDate({required Function(DateTime) onDatePicked, DateTime? initialDate}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      onDatePicked(picked);
    }
  }

  // Calculate PM 1 to PM 20 (every 6 months)
  void _calculatePmDates(DateTime pm1) {
    List<String> dates = [];
    dates.add(_dateFormat.format(pm1));

    DateTime tempDate = pm1;
    for (int i = 2; i <= 20; i++) {
      tempDate = DateTime(tempDate.year, tempDate.month + 6, tempDate.day);
      dates.add(_dateFormat.format(tempDate));
    }
    setState(() {
      _pm1Date = pm1;
      _pmDates = dates;
    });
  }

  // Save to Firestore AND Schedule Notifications (End Date + PM 2 to PM 20)
  Future<void> _saveRecord() async {
    if (_startDate == null || _endDate == null || _pm1Date == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select all dates')));
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. Save to Firebase
      await FirebaseFirestore.instance.collection('records').add({
        'location': _locationController.text.trim(),
        'systemName': _systemController.text.trim(),
        'ownerName': _ownerController.text.trim(),
        'startDate': _dateFormat.format(_startDate!),
        'endDate': _dateFormat.format(_endDate!),
        'pmDates': _pmDates,
        'enteredBy': widget.enteredBy,
        'timestamp': FieldValue.serverTimestamp(),
      });

      final now = DateTime.now();

      // 2. Schedule Notification for End Date
      try {
        DateTime endDate = _dateFormat.parse(_dateFormat.format(_endDate!));
        DateTime reminderDate = endDate.subtract(const Duration(days: 1)); // 1 day before

        if (reminderDate.isAfter(now)) {
          await NotificationHelper.scheduleReminder(
            id: DateTime.now().millisecondsSinceEpoch.remainder(100000), // Unique ID
            title: 'End Date Reminder: ${_locationController.text}',
            body: 'The End Date is tomorrow (${_dateFormat.format(_endDate!)}). Please check!',
            scheduledDate: reminderDate,
          );
        }
      } catch (e) {
        print("Error scheduling End Date notification: $e");
      }

      // 3. Schedule Notifications for PM 2 to PM 20
      for (int i = 1; i < _pmDates.length; i++) {
        try {
          DateTime pmDate = _dateFormat.parse(_pmDates[i]);
          DateTime reminderDate = pmDate.subtract(const Duration(days: 1)); // 1 day before

          if (reminderDate.isAfter(now)) {
            await NotificationHelper.scheduleReminder(
              id: DateTime.now().millisecondsSinceEpoch.remainder(100000) + i,
              title: 'PM Reminder: ${_locationController.text}',
              body: 'PM ${i + 1} is scheduled for tomorrow (${_pmDates[i]}). Please prepare!',
              scheduledDate: reminderDate,
            );
          }
        } catch (e) {
          print("Error scheduling notification for PM ${i + 1}: $e");
        }
      }

      // 4. Show success message and go back
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Record Saved Successfully!')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A8A),
        title: Text(_currentStep == 1 ? 'New Record Details' : 'Select Dates', style: const TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (_currentStep == 2) {
              setState(() => _currentStep = 1);
            } else {
              Navigator.pop(context);
            }
          },
        ),
      ),
      body: _currentStep == 1 ? _buildStep1() : _buildStep2(),
    );
  }

  // STEP 1 UI
  Widget _buildStep1() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Enter the site information below.', style: TextStyle(color: Colors.grey, fontSize: 16)),
          const SizedBox(height: 24),
          TextField(
            controller: _locationController,
            decoration: InputDecoration(labelText: 'Site / Location', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _systemController,
            decoration: InputDecoration(labelText: 'System Type', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _ownerController,
            decoration: InputDecoration(labelText: 'Owner Name', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          ),
          const SizedBox(height: 40),
          SizedBox(
            height: 55,
            child: ElevatedButton(
              onPressed: () {
                if (_locationController.text.isEmpty || _systemController.text.isEmpty || _ownerController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please fill all fields')));
                } else {
                  setState(() => _currentStep = 2);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E3A8A),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Next', style: TextStyle(fontSize: 18, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  // STEP 2 UI
  Widget _buildStep2() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Select the Start, End, and first PM date.', style: TextStyle(color: Colors.grey, fontSize: 16)),
          const SizedBox(height: 24),

          // Start Date Button
          InkWell(
            onTap: () => _pickDate(onDatePicked: (date) => setState(() => _startDate = date)),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Start Date', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(_startDate == null ? 'Tap to select' : _dateFormat.format(_startDate!), style: TextStyle(color: _startDate == null ? Colors.grey : const Color(0xFF10B981))),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // End Date Button
          InkWell(
            onTap: () => _pickDate(onDatePicked: (date) => setState(() => _endDate = date)),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('End Date', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(_endDate == null ? 'Tap to select' : _dateFormat.format(_endDate!), style: TextStyle(color: _endDate == null ? Colors.grey : const Color(0xFF10B981))),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // The PM Box
          Container(
            height: 300,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  // PM 1 Clickable Row
                  InkWell(
                    onTap: () => _pickDate(onDatePicked: (date) => _calculatePmDates(date)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('PM 1 (Tap to select)', style: TextStyle(fontWeight: FontWeight.bold, color: _pm1Date == null ? Colors.red : const Color(0xFF1F2937))),
                          Text(_pm1Date == null ? '--/--/----' : _dateFormat.format(_pm1Date!), style: const TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                  const Divider(),

                  // PM 2 to PM 20 List
                  if (_pmDates.isNotEmpty)
                    ..._pmDates.asMap().entries.map((entry) {
                      int index = entry.key;
                      String date = entry.value;
                      if (index == 0) return const SizedBox.shrink(); // Skip PM 1 as we drew it above

                      return Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('PM ${index + 1}', style: const TextStyle(color: Colors.grey)),
                                Text(date, style: const TextStyle(fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ),
                          const Divider(),
                        ],
                      );
                    }).toList(),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32),

          // Submit Button
          SizedBox(
            height: 55,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _saveRecord,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Submit Record', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }
}