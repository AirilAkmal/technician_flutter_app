import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationsScreen extends StatefulWidget {
  final String userName; // ADDED: To track who is reading
  const NotificationsScreen({super.key, required this.userName});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _upcomingReminders = [];

  @override
  void initState() {
    super.initState();
    _fetchUpcomingReminders();
    _markAsRead(); // ADDED: Mark as read for this specific user
  }

  // ADDED: Save the read date specific to the user
  Future<void> _markAsRead() async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toString().split(' ')[0];
    await prefs.setString('last_read_date_${widget.userName}', today);
  }

  Future<void> _fetchUpcomingReminders() async {
    try {
      final now = DateTime.now();
      final tomorrow = now.add(const Duration(days: 1));
      final tomorrowDate = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);

      final snapshot = await FirebaseFirestore.instance.collection('records').get();

      List<Map<String, dynamic>> reminders = [];

      for (var doc in snapshot.docs) {
        var data = doc.data();

        // 1. CHECK END DATE
        String endDateStr = data['endDate'] ?? '';
        if (endDateStr.isNotEmpty) {
          try {
            DateTime endDate = DateFormat('dd/MM/yyyy').parse(endDateStr);
            DateTime endDateOnly = DateTime(endDate.year, endDate.month, endDate.day);
            if (endDateOnly.isAtSameMomentAs(tomorrowDate)) {
              reminders.add({
                'location': data['location'] ?? 'Unknown Location',
                'ownerName': data['ownerName'] ?? 'Unknown Owner',
                'type': 'End Date',
                'date': endDateStr,
              });
            }
          } catch (e) {
            print("Error parsing end date: $e");
          }
        }

        // 2. CHECK PM DATES
        List<dynamic> pmDates = data['pmDates'] ?? [];
        for (int i = 0; i < pmDates.length; i++) {
          try {
            DateTime pmDate = DateFormat('dd/MM/yyyy').parse(pmDates[i]);
            DateTime pmDateOnly = DateTime(pmDate.year, pmDate.month, pmDate.day);

            if (pmDateOnly.isAtSameMomentAs(tomorrowDate)) {
              reminders.add({
                'location': data['location'] ?? 'Unknown Location',
                'ownerName': data['ownerName'] ?? 'Unknown Owner',
                'type': 'PM ${i + 1}',
                'date': pmDates[i],
              });
            }
          } catch (e) {
            print("Error parsing date: $e");
          }
        }
      }

      setState(() {
        _upcomingReminders = reminders;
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
        title: const Text('Notifications', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1E3A8A)))
          : _upcomingReminders.isEmpty
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.notifications_off, size: 80, color: Colors.grey),
            SizedBox(height: 16),
            Text("No PM reminders for tomorrow.", style: TextStyle(fontSize: 18, color: Colors.grey)),
          ],
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _upcomingReminders.length,
        itemBuilder: (context, index) {
          final reminder = _upcomingReminders[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            color: Colors.white,
            elevation: 2,
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFFEF3C7), // Light Yellow
                child: Icon(Icons.warning_amber_rounded, color: Colors.orange),
              ),
              title: Text(
                '${reminder['type']} Tomorrow!', // Shows "End Date Tomorrow!" or "PM X Tomorrow!"
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Text('Location: ${reminder['location']}', style: const TextStyle(color: Color(0xFF1F2937))),
                  Text('Owner: ${reminder['ownerName']}', style: const TextStyle(color: Colors.grey)),
                  Text('Date: ${reminder['date']}', style: const TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}