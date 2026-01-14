import 'package:flutter/material.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Navigation Bar Demo',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const BottomNavBarExample(),
    );
  }
}

class BottomNavBarExample extends StatefulWidget {
  const BottomNavBarExample({super.key});

  @override
  _BottomNavBarExampleState createState() => _BottomNavBarExampleState();
}

class _BottomNavBarExampleState extends State<BottomNavBarExample> {
  int _selectedIndex = 0;

  // List of pages for each tab
  final List<Widget> _pages = [
    const Center(child: Text('🏠 Home Page', style: TextStyle(fontSize: 24))),
    const Center(child: Text('👤 Profile Page', style: TextStyle(fontSize: 24))),
    const Center(child: Text('⚙️ Settings Page', style: TextStyle(fontSize: 24))),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  // 🔴 EMERGENCY POPUP FUNCTION
  void _showEmergencyPopup() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("🚨 Emergency Alert"),
          content: const Text("Are you sure you want to activate the emergency alert?"),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("🚨 Emergency Activated!")),
                );
              },
              child: const Text("Activate Emergency"),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('CareConnect')),
      body: _pages[_selectedIndex],

      // 🔴 EMERGENCY BUTTON ON EVERY PAGE
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.red,
        onPressed: _showEmergencyPopup,
        child: const Icon(Icons.sos, size: 30),
      ),

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}

