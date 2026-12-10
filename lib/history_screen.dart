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
  bool _isSelectionMode = false;
  List<Map<String, dynamic>> _records = [];
  Set<String> _selectedIds = {}; // Stores the IDs of selected records

  @override
  void initState() {
    super.initState();
    _fetchRecords();
  }

  Future<void> _fetchRecords() async {
    setState(() => _isLoading = true);
    try {
      final snapshot = await FirebaseFirestore.instance.collection('records').get();
      setState(() {
        _records = snapshot.docs.map((doc) {
          var data = doc.data();
          data['id'] = doc.id;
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

  // --- DELETE LOGIC ---

  Future<void> _deleteSelected() async {
    if (_selectedIds.isEmpty) {
      setState(() => _isSelectionMode = false);
      return;
    }

    // Show confirmation dialog
    bool confirm = await _showConfirmDialog("Delete ${_selectedIds.length} records?");
    if (!confirm) return;

    setState(() => _isLoading = true);
    try {
      final batch = FirebaseFirestore.instance.batch();
      for (String id in _selectedIds) {
        batch.delete(FirebaseFirestore.instance.collection('records').doc(id));
      }
      await batch.commit(); // Deletes all selected at once

      _selectedIds.clear();
      _isSelectionMode = false;
      _fetchRecords(); // Refresh list
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error deleting: $e')));
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _deleteAll() async {
    if (_records.isEmpty) return;

    bool confirm = await _showConfirmDialog("Delete ALL records? This cannot be undone.");
    if (!confirm) return;

    setState(() => _isLoading = true);
    try {
      final batch = FirebaseFirestore.instance.batch();
      for (var record in _records) {
        batch.delete(FirebaseFirestore.instance.collection('records').doc(record['id']));
      }
      await batch.commit();

      _selectedIds.clear();
      _isSelectionMode = false;
      _fetchRecords();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error deleting all: $e')));
        setState(() => _isLoading = false);
      }
    }
  }

  Future<bool> _showConfirmDialog(String message) async {
    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Delete'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    ) ??
        false;
  }

  // --- UI BUILD ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A8A),
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          _isSelectionMode ? '${_selectedIds.length} Selected' : 'Record History',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          // The "Select" / "Delete" button
          TextButton(
            onPressed: () {
              if (_isSelectionMode) {
                _deleteSelected(); // If in selection mode, act as Delete button
              } else {
                setState(() {
                  _isSelectionMode = true; // Turn on selection mode
                });
              }
            },
            child: Text(
              _isSelectionMode ? 'Delete' : 'Select',
              style: TextStyle(
                  color: _isSelectionMode ? Colors.redAccent : Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold
              ),
            ),
          ),
          // Cancel selection button
          if (_isSelectionMode)
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () {
                setState(() {
                  _isSelectionMode = false;
                  _selectedIds.clear();
                });
              },
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1E3A8A)))
          : _records.isEmpty
          ? const Center(child: Text("No records found."))
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _records.length,
        itemBuilder: (context, index) {
          final record = _records[index];
          final pmDates = record['pmDates'] as List<dynamic>? ?? [];
          String pm1Date = pmDates.isNotEmpty ? pmDates[0] : 'N/A';
          bool isSelected = _selectedIds.contains(record['id']);

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: isSelected ? const BorderSide(color: Color(0xFF1E3A8A), width: 2) : BorderSide.none,
            ),
            color: isSelected ? const Color(0xFFE0E7FF) : Colors.white, // Light blue when selected
            elevation: 2,
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              // Show checkbox if in selection mode
              leading: _isSelectionMode
                  ? Checkbox(
                value: isSelected,
                activeColor: const Color(0xFF1E3A8A),
                onChanged: (bool? value) {
                  setState(() {
                    if (value == true) {
                      _selectedIds.add(record['id']);
                    } else {
                      _selectedIds.remove(record['id']);
                    }
                  });
                },
              )
                  : null,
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
                    style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              trailing: _isSelectionMode
                  ? null
                  : const Icon(Icons.arrow_forward_ios, color: Color(0xFF1E3A8A), size: 20),
              onTap: () {
                if (_isSelectionMode) {
                  // Toggle selection
                  setState(() {
                    if (isSelected) {
                      _selectedIds.remove(record['id']);
                    } else {
                      _selectedIds.add(record['id']);
                    }
                  });
                } else {
                  // Navigate to Edit Screen
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => EditRecordScreen(record: record),
                    ),
                  ).then((_) => _fetchRecords());
                }
              },
            ),
          );
        },
      ),
      // Floating Action Button for "Delete All"
      floatingActionButton: (!_isSelectionMode && _records.isNotEmpty)
          ? FloatingActionButton.extended(
        onPressed: _deleteAll,
        backgroundColor: Colors.red,
        icon: const Icon(Icons.delete_sweep, color: Colors.white),
        label: const Text('Delete All', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      )
          : null,
    );
  }
}

// ==========================================
// EDIT SCREEN (Remains the same)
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
    _startDate = DateFormat('dd/MM/yyyy').parse(widget.record['startDate']);
    _endDate = DateFormat('dd/MM/yyyy').parse(widget.record['endDate']);
    _pmDates = List<String>.from(widget.record['pmDates'] ?? []);
  }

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
                                  _recalculatePmDates(newDate);
                                } else {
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