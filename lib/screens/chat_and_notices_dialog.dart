import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../services/api_service.dart';
import '../services/fcm_service.dart';

class ChatAndNoticesDialog extends StatefulWidget {
  final String currentUserEmail;
  final String currentUserName;
  final bool isAdmin;
  final List<Map<String, dynamic>> users;

  const ChatAndNoticesDialog({
    super.key,
    required this.currentUserEmail,
    required this.currentUserName,
    required this.isAdmin,
    required this.users,
  });

  @override
  State<ChatAndNoticesDialog> createState() => _ChatAndNoticesDialogState();
}

class _ChatAndNoticesDialogState extends State<ChatAndNoticesDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Chat state
  String? _selectedPeerEmail;
  String? _selectedPeerName;
  List<Map<String, dynamic>> _messages = [];
  bool _loadingMessages = false;
  final TextEditingController _msgController = TextEditingController();

  // Announcements state
  List<Map<String, dynamic>> _announcements = [];
  bool _loadingAnnouncements = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadAnnouncements();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _msgController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _postAction(Map<String, dynamic> payload) async {
    final resp = await http.post(
      Uri.parse(ApiService.scriptUrl),
      headers: {
        'Content-Type': 'text/plain;charset=utf-8',
        'Accept': 'application/json',
      },
      body: json.encode(payload),
    );
    return json.decode(resp.body) as Map<String, dynamic>;
  }

  Future<void> _loadMessages(String peerEmail) async {
    setState(() => _loadingMessages = true);
    try {
      final res = await _postAction({
        'action': 'getChatMessages',
        'userEmail': widget.currentUserEmail,
        'otherEmail': peerEmail,
      });
      if (mounted && res['success'] == true) {
        setState(() {
          _messages = List<Map<String, dynamic>>.from(res['messages'] ?? []);
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loadingMessages = false);
  }

  Future<void> _sendMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty || _selectedPeerEmail == null) return;
    _msgController.clear();
    try {
      await _postAction({
        'action': 'sendChatMessage',
        'senderEmail': widget.currentUserEmail,
        'senderName': widget.currentUserName,
        'receiverEmail': _selectedPeerEmail,
        'message': text,
      });
      await _loadMessages(_selectedPeerEmail!);
    } catch (_) {}
  }

  Future<void> _loadAnnouncements() async {
    setState(() => _loadingAnnouncements = true);
    try {
      final res = await _postAction({
        'action': 'getAnnouncements',
        'userEmail': widget.currentUserEmail,
      });
      if (mounted && res['success'] == true) {
        setState(() {
          _announcements =
              List<Map<String, dynamic>>.from(res['announcements'] ?? []);
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loadingAnnouncements = false);
  }

  Future<void> _respondAnnouncement(String id, String status) async {
    try {
      await _postAction({
        'action': 'respondAnnouncement',
        'announcementId': id,
        'userEmail': widget.currentUserEmail,
        'userName': widget.currentUserName,
        'status': status,
      });
      await _loadAnnouncements();
    } catch (_) {}
  }

  Future<void> _showNewBroadcastDialog() async {
    final titleCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    bool requireConfirm = true;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Send Broadcast to All Users'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Title (e.g. Team Meeting at 5 PM)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: msgCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Message',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Require Confirmation (Yes / No)'),
                value: requireConfirm,
                onChanged: (v) => setDlgState(() => requireConfirm = v ?? true),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final title = titleCtrl.text.trim();
                final body = msgCtrl.text.trim();
                if (body.isEmpty) return;
                Navigator.pop(ctx);
                final res = await _postAction({
                  'action': 'sendBroadcast',
                  'title': title.isEmpty ? 'Announcement' : title,
                  'message': body,
                  'requireConfirmation': requireConfirm,
                  'createdBy': widget.currentUserName,
                });
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          'Broadcast sent to ${res['sent'] ?? 0} devices'),
                    ),
                  );
                  _loadAnnouncements();
                }
              },
              child: const Text('Send to All'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showResponsesDialog(String id, String title) async {
    final res = await _postAction({
      'action': 'getAnnouncementResponses',
      'announcementId': id,
    });
    if (!mounted) return;
    final responses =
        List<Map<String, dynamic>>.from(res['responses'] ?? []);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Responses: $title'),
        content: SizedBox(
          width: 400,
          height: 320,
          child: responses.isEmpty
              ? const Center(child: Text('No responses yet.'))
              : ListView.builder(
                  itemCount: responses.length,
                  itemBuilder: (_, i) {
                    final r = responses[i];
                    final status = (r['status'] ?? '').toString();
                    final isConfirmed = status == 'Confirmed';
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        isConfirmed ? Icons.check_circle : Icons.cancel,
                        color: isConfirmed ? Colors.green : Colors.red,
                      ),
                      title: Text(r['userName']?.toString() ?? ''),
                      subtitle: Text(r['userEmail']?.toString() ?? ''),
                      trailing: Text(
                        status,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isConfirmed ? Colors.green : Colors.red,
                        ),
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final peerUsers = widget.users
        .where((u) =>
            (u['email'] ?? '').toString().trim().toLowerCase() !=
            widget.currentUserEmail.trim().toLowerCase())
        .toList();

    return Dialog(
      child: SizedBox(
        width: 720,
        height: 540,
        child: Column(
          children: [
            Container(
              color: Colors.indigo.shade700,
              child: Row(
                children: [
                  Expanded(
                    child: TabBar(
                      controller: _tabController,
                      labelColor: Colors.white,
                      unselectedLabelColor: Colors.white70,
                      indicatorColor: Colors.amber,
                      tabs: const [
                        Tab(icon: Icon(Icons.chat), text: '1-to-1 Chat'),
                        Tab(icon: Icon(Icons.campaign), text: 'Notices'),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      FcmService.lastToken != null
                          ? Icons.notifications_active
                          : Icons.notifications_off,
                      color: FcmService.lastToken != null
                          ? Colors.amber
                          : Colors.white70,
                    ),
                    tooltip: FcmService.lastToken != null
                        ? 'Push Notifications Active'
                        : 'Enable Push Notifications',
                    onPressed: () async {
                      final token = await FcmService.registerTokenForUser(
                        widget.currentUserEmail,
                      );
                      if (!mounted) return;
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            token != null
                                ? 'Push notifications enabled!'
                                : 'Could not enable push: ${FcmService.lastError ?? "Check browser site permissions"}',
                          ),
                        ),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // TAB 1: 1-to-1 Chat
                  Row(
                    children: [
                      SizedBox(
                        width: 220,
                        child: ListView.builder(
                          itemCount: peerUsers.length,
                          itemBuilder: (_, i) {
                            final u = peerUsers[i];
                            final email = (u['email'] ?? '').toString();
                            final name = (u['name'] ?? email).toString();
                            final selected = email == _selectedPeerEmail;
                            return ListTile(
                              selected: selected,
                              selectedTileColor: Colors.indigo.shade50,
                              title: Text(name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis),
                              subtitle: Text(email,
                                  style: const TextStyle(fontSize: 11),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis),
                              onTap: () {
                                setState(() {
                                  _selectedPeerEmail = email;
                                  _selectedPeerName = name;
                                });
                                _loadMessages(email);
                              },
                            );
                          },
                        ),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(
                        child: _selectedPeerEmail == null
                            ? const Center(
                                child: Text('Select a user to start chatting'))
                            : Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    color: Colors.grey.shade100,
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            _selectedPeerName ??
                                                _selectedPeerEmail!,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.refresh,
                                              size: 18),
                                          onPressed: () => _loadMessages(
                                              _selectedPeerEmail!),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: _loadingMessages
                                        ? const Center(
                                            child: CircularProgressIndicator())
                                        : ListView.builder(
                                            padding: const EdgeInsets.all(10),
                                            itemCount: _messages.length,
                                            itemBuilder: (_, i) {
                                              final m = _messages[i];
                                              final isMe = (m['senderEmail'] ??
                                                          '')
                                                      .toString()
                                                      .toLowerCase() ==
                                                  widget.currentUserEmail
                                                      .trim()
                                                      .toLowerCase();
                                              return Align(
                                                alignment: isMe
                                                    ? Alignment.centerRight
                                                    : Alignment.centerLeft,
                                                child: Container(
                                                  margin: const EdgeInsets
                                                      .symmetric(vertical: 4),
                                                  padding: const EdgeInsets.all(
                                                      10),
                                                  decoration: BoxDecoration(
                                                    color: isMe
                                                        ? Colors.indigo.shade100
                                                        : Colors.grey.shade200,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  child: Text(
                                                      m['message']?.toString() ??
                                                          ''),
                                                ),
                                              );
                                            },
                                          ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(8.0),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: TextField(
                                            controller: _msgController,
                                            decoration: const InputDecoration(
                                              hintText: 'Type a message...',
                                              border: OutlineInputBorder(),
                                              isDense: true,
                                            ),
                                            onSubmitted: (_) => _sendMessage(),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        IconButton(
                                          icon: const Icon(Icons.send,
                                              color: Colors.indigo),
                                          onPressed: _sendMessage,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
                  // TAB 2: Notices / Broadcasts
                  Column(
                    children: [
                      if (widget.isAdmin)
                        Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: ElevatedButton.icon(
                              onPressed: _showNewBroadcastDialog,
                              icon: const Icon(Icons.campaign),
                              label: const Text('Notify All Users'),
                            ),
                          ),
                        ),
                      Expanded(
                        child: _loadingAnnouncements
                            ? const Center(child: CircularProgressIndicator())
                            : _announcements.isEmpty
                                ? const Center(child: Text('No notices yet.'))
                                : ListView.builder(
                                    padding: const EdgeInsets.all(10),
                                    itemCount: _announcements.length,
                                    itemBuilder: (_, i) {
                                      final a = _announcements[i];
                                      final req =
                                          a['requireConfirmation'] == true;
                                      final myResp =
                                          (a['myResponse'] ?? '').toString();
                                      return Card(
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                a['title']?.toString() ?? '',
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 15),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(a['message']?.toString() ??
                                                  ''),
                                              const SizedBox(height: 8),
                                              Row(
                                                children: [
                                                  if (req) ...[
                                                    if (myResp.isNotEmpty)
                                                      Chip(
                                                          label: Text(
                                                              'Your response: $myResp'))
                                                    else ...[
                                                      ElevatedButton(
                                                        onPressed: () =>
                                                            _respondAnnouncement(
                                                                a['id'],
                                                                'Confirmed'),
                                                        child: const Text(
                                                            'Confirm'),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      OutlinedButton(
                                                        onPressed: () =>
                                                            _respondAnnouncement(
                                                                a['id'],
                                                                'Declined'),
                                                        child: const Text(
                                                            "Can't Join"),
                                                      ),
                                                    ],
                                                  ],
                                                  const Spacer(),
                                                  if (widget.isAdmin && req)
                                                    TextButton(
                                                      onPressed: () =>
                                                          _showResponsesDialog(
                                                              a['id'],
                                                              a['title'] ?? ''),
                                                      child: const Text(
                                                          'View Responses'),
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
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
