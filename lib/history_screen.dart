import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _records = [];

  @override
  void initState() {
    super.initState();
    _fetchRecords();
  }

  Future<void> _fetchRecords() async {
    try {
      final snapshot = await FirebaseFirestore.instance.collection('records').get();
      setState(() {
        _records = snapshot.docs.map((doc) {
          var data = doc.data();
          data['id'] = doc.id; // Store the document ID for editing later
          return data;
        }).toList();
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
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
        title: const Text('Record History', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1E3A8A)))
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _records.length,
        itemBuilder: (context, index) {
          final record = _records[index];
          final pmDates = record['pmDates'] as List<dynamic>? ?? [];
          String pm1Date = pmDates.isNotEmpty ? pmDates[0] : 'N/A';

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            color: Colors.white,
            elevation: 2,
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              title: Text(
                record['location'] ?? 'No Location',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF1F2937)),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  Text('Owner: ${record['ownerName'] ?? 'N/A'}', style: const TextStyle(color: Colors.grey)),
                  Text('Start Date: ${record['startDate'] ?? 'N/A'}', style: const TextStyle(color: Colors.grey)),
                  Text('End Date: ${record['endDate'] ?? 'N/A'}', style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 8),
                  Text(
                    'PM 1 Date: $pm1Date',
                    style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold), // Green text
                  ),
                ],
              ),
              trailing: const Icon(Icons.arrow_forward_ios, color: Color(0xFF1E3A8A), size: 20),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => EditRecordScreen(record: record),
                  ),
                ).then((_) => _fetchRecords()); // Refresh list when returning from edit
              },
            ),
          );
        },
      ),
    );
  }
}

// ==========================================
// EDIT SCREEN (The Big PM Box)
// ==========================================
class EditRecordScreen extends StatefulWidget {
  final Map<String, dynamic> record;
  const EditRecordScreen({super.key, required this.record});

  @override
  State<EditRecordScreen> createState() => _EditRecordScreenState();
}

class _EditRecordScreenState extends State<EditRecordScreen> {
  late DateTime _startDate;
  late DateTime _endDate;
  late List<String> _pmDates;
  bool _isLoading = false;

  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  @override
  void initState() {
    super.initState();
    // Load existing dates
    _startDate = DateFormat('dd/MM/yyyy').parse(widget.record['startDate']);
    _endDate = DateFormat('dd/MM/yyyy').parse(widget.record['endDate']);
    _pmDates = List<String>.from(widget.record['pmDates'] ?? []);
  }

  // Helper to pick a date
  Future<void> _pickDate({required Function(DateTime) onDatePicked, required DateTime initialDate}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      onDatePicked(picked);
    }
  }

  // Recalculate PMs if PM 1 is changed
  void _recalculatePmDates(DateTime pm1) {
    List<String> dates = [];
    dates.add(_dateFormat.format(pm1));

    DateTime tempDate = pm1;
    for (int i = 2; i <= 20; i++) {
      tempDate = DateTime(tempDate.year, tempDate.month + 6, tempDate.day);
      dates.add(_dateFormat.format(tempDate));
    }
    setState(() {
      _pmDates = dates;
    });
  }

  Future<void> _saveChanges() async {
    setState(() => _isLoading = true);
    try {
      await FirebaseFirestore.instance.collection('records').doc(widget.record['id']).update({
        'startDate': _dateFormat.format(_startDate),
        'endDate': _dateFormat.format(_endDate),
        'pmDates': _pmDates,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved Successfully!')));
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
        title: const Text('Edit Schedule', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Location: ${widget.record['location']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1F2937))),
            Text('Owner: ${widget.record['ownerName']}', style: const TextStyle(fontSize: 16, color: Colors.grey)),
            const SizedBox(height: 16),

            // Start Date Edit Card
            InkWell(
              onTap: () => _pickDate(initialDate: _startDate, onDatePicked: (date) => setState(() => _startDate = date)),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Start Date', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text(_dateFormat.format(_startDate), style: const TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),

            // End Date Edit Card
            InkWell(
              onTap: () => _pickDate(initialDate: _endDate, onDatePicked: (date) => setState(() => _endDate = date)),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('End Date', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text(_dateFormat.format(_endDate), style: const TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // The Big PM Box
            Expanded(
              child: Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: _pmDates.asMap().entries.map((entry) {
                      int index = entry.key;
                      String date = entry.value;
                      DateTime parsedDate = DateFormat('dd/MM/yyyy').parse(date);

                      return Column(
                        children: [
                          InkWell(
                            onTap: () => _pickDate(
                              initialDate: parsedDate,
                              onDatePicked: (newDate) {
                                if (index == 0) {
                                  // If PM 1 changed, recalculate all
                                  _recalculatePmDates(newDate);
                                } else {
                                  // Just change that specific PM
                                  setState(() {
                                    _pmDates[index] = _dateFormat.format(newDate);
                                  });
                                }
                              },
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12.0),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('PM ${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1F2937))),
                                  Text(date, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1F2937))),
                                ],
                              ),
                            ),
                          ),
                          const Divider(),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Save Button
            SizedBox(
              height: 55,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _saveChanges,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Save Changes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
