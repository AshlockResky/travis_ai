import 'package:flutter/material.dart';

void main() => runApp(const TravisApp());

class TravisApp extends StatelessWidget {
  const TravisApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TRAVIS AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0B0F19),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00E5FF),
          secondary: Color(0xFF00B8D4),
          surface: Color(0xFF151B2B),
          onSurface: Colors.white,
        ),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0B0F19),
          elevation: 0,
          centerTitle: false,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _textController = TextEditingController();

  final List<Map<String, dynamic>> _messages = [
    {
      'isUser': false,
      'text': 'Good morning, Sir. TRAVIS online — voice, vision, memory, CAD/CAM, and your daily schedule all normal. What are we building, managing, or defending today?',
    },
    {
      'isUser': true,
      'text': 'Remind me to call the plumber at 3 PM, and also generate a 2D DXF for a 100x60mm mounting plate with 4 holes.',
    },
    {
      'isUser': false,
      'text': 'Calendar updated with the plumber reminder at 3:00 PM, Sir. Here is the Python CadQuery script for the mounting plate:',
      'hasFile': true,
      'fileName': 'mounting_plate.dxf',
      'fileSize': '2.4 KB',
      'code': "import cadquery as cq\nplate = cq.Workplane('XY').box(100, 60, 5)\nfor p in [(10,10),(90,10),(90,50),(10,50)]:\n  plate = plate.faces('>Z').workplane().centerPlane(...).hole(6)\ncq.exporters.export(plate, 'mounting_plate.dxf')",
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: const HistoryDrawer(),
      appBar: _buildAppBar(),
      body: Column(
        children: [
          _buildCapabilityChips(),
          _buildLimitBanner(),
          Expanded(child: _buildChatList()),
          _buildInputBar(),
        ],
      ),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.menu, color: Color(0xFF00E5FF)),
        onPressed: () => _scaffoldKey.currentState?.openDrawer(),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.hexagon, color: Color(0xFF00E5FF), size: 24),
              SizedBox(width: 8),
              Text('TRAVIS AI', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
            ],
          ),
          const Text('Your Technical & Personal Assistant', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
        ],
      ),
      actions: [
        IconButton(icon: const Icon(Icons.settings, color: Color(0xFF94A3B8)), onPressed: () {}),
        const CircleAvatar(radius: 16, backgroundColor: Color(0xFF00E5FF), child: Icon(Icons.person, size: 18, color: Colors.black)),
        const SizedBox(width: 10),
      ],
    );
  }

  Widget _buildCapabilityChips() {
    return SizedBox(
      height: 45,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          _buildChip('CAD / CNC'), _buildChip('CFD'), _buildChip('Cybersecurity'),
          _buildChip('Vision'), _buildChip('Voice'), _buildChip('Memory'),
        ],
      ),
    );
  }

  Widget _buildChip(String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Chip(
        label: Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF00E5FF), fontWeight: FontWeight.w500)),
        backgroundColor: const Color(0xFF0B0F19),
        side: const BorderSide(color: Color(0xFF00E5FF), width: 0.5),
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  Widget _buildLimitBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF151B2B),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('12/15 chats used • Resets in 2h 15m', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: 0.8,
              backgroundColor: Colors.grey[800],
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF00E5FF)),
              minHeight: 4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatList() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _messages.length,
      itemBuilder: (context, index) => ChatBubble(message: _messages[index]),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: Color(0xFF151B2B),
        border: Border(top: BorderSide(color: Color(0xFF1E293B))),
      ),
      child: Row(
        children: [
          const Icon(Icons.attach_file, color: Color(0xFF94A3B8)),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _textController,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                hintText: 'Ask TRAVIS anything — schedule, build, code...',
                hintStyle: TextStyle(color: Color(0xFF64748B)),
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            decoration: const BoxDecoration(color: Color(0xFF00E5FF), shape: BoxShape.circle),
            child: IconButton(
              icon: const Icon(Icons.arrow_upward, color: Colors.black),
              onPressed: () => _textController.clear(),
            ),
          ),
        ],
      ),
    );
  }
}

class ChatBubble extends StatelessWidget {
  final Map<String, dynamic> message;
  const ChatBubble({super.key, required this.message});
  @override
  Widget build(BuildContext context) {
    final bool isUser = message['isUser'] ?? false;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(14),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.85),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFF003366) : const Color(0xFF151B2B),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          border: Border.all(color: isUser ? Colors.transparent : const Color(0xFF00E5FF).withOpacity(0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isUser) ...[
              Row(
                children: [
                  Icon(Icons.hexagon, color: Theme.of(context).colorScheme.primary, size: 18),
                  const SizedBox(width: 8),
                  const Text('TRAVIS AI', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                ],
              ),
              const SizedBox(height: 8),
            ],
            Text(message['text'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 15)),
            if (message['hasFile'] == true) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF334155)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(message['code'] ?? '', style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: Color(0xFF00E5FF))),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: Text('${message['fileName']} (${message['fileSize']})', style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)))),
                        TextButton.icon(
                          onPressed: () {},
                          icon: const Icon(Icons.download, size: 16, color: Color(0xFF00E5FF)),
                          label: const Text('Download', style: TextStyle(color: Color(0xFF00E5FF), fontSize: 12)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class HistoryDrawer extends StatelessWidget {
  const HistoryDrawer({super.key});
  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: const Color(0xFF0B0F19),
      child: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Chat History', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
                  Icon(Icons.close, color: Colors.white),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {},
                      icon: const Icon(Icons.add),
                      label: const Text('New Chat'),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00E5FF), foregroundColor: Colors.black),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton(onPressed: () {}, icon: const Icon(Icons.delete, color: Colors.redAccent)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _buildHistoryItem(context, 'Morning Briefing & Weather', 'Today, 07:00', Icons.wb_sunny),
                  _buildHistoryItem(context, 'CNC Bracket G-code', 'Oct 24, 11:05', Icons.precision_manufacturing),
                  _buildHistoryItem(context, 'Wi-Fi Security Audit', 'Oct 22, 16:30', Icons.security),
                  _buildHistoryItem(context, 'Grocery & Meal Prep', 'Oct 23, 18:00', Icons.shopping_cart),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryItem(BuildContext context, String title, String date, IconData icon) {
    return ListTile(
      leading: Icon(icon, color: const Color(0xFF00E5FF)),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      subtitle: Text(date, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
      onTap: () => Navigator.pop(context),
    );
  }
}
